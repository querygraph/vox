'use strict'

// Run the installed extension API on hosts without a graphical desktop.
// Only run a VSIX already compared with locally reviewed inputs.
const assert = require('node:assert/strict')
const fs = require('node:fs/promises')
const os = require('node:os')
const path = require('node:path')
const dir = path.resolve(process.argv[2])
const runner = require(path.join(dir, 'runner'))
const protocol = require(path.join(dir, 'protocol'))
const sources = require(path.join(dir, 'sources'))
const text = require(path.join(dir, 'core/text'))
const {Proofs} = require(path.join(dir, 'proofs'))

async function checkExamples(tool, settings, signal) {
  const cases = [
    ['panel', ['panel.ml'], ['Code.safe_press'], 12, ['--only', 'press']],
    ['bands', ['band.ml', 'band.mli', 'band.antt'], ['Code.contract_next', 'law_next'], 24],
    ['words', ['words.ml', 'words.mli'], ['Code.contract_direct'], 0, ['--only', 'direct']],
    ['words', ['words.ml', 'words.mli'], ['Code.contract_mark'], 30, ['--only', 'mark']]
  ]
  const root = path.resolve(__dirname, '../../../examples')
  for (const [sample, names, expected, scheduler, selection = []] of cases) {
    const snapshot = {file: names[0], files: {}}
    for (const name of names) snapshot.files[name] = await fs.readFile(path.join(root, sample, name))
    const report = await sources.stage(settings.cwd, snapshot, input =>
      runner.run(tool, settings, ['check', input, ...selection, '-j', '2'], undefined, signal))
    assert.equal(report.proof, true)
    const proof = report.evidence
    if (sample === 'words') {
      const result = protocol.verified(report, snapshot, selection[1])
      assert.equal(result.statement, 'Each result satisfies begins')
      assert.deepEqual(result.scope.included, ['begins', selection[1]])
      assert.deepEqual(proof.linkRuntime, ['aurox.cmx', 'aurox__Parallel.cmx', 'aurox__Scheduler.cmx'])
      assert.equal(!!proof.parallel, scheduler > 0)
    }
    assert.deepEqual(proof.kernels, ['new', 'proved'])
    assert.deepEqual(proof.axioms, [])
    for (const claim of expected) assert(proof.claims.includes(claim), claim)
    assert.equal(proof.claims.filter(c => c.startsWith('Code.Parallel.')).length, scheduler)
    assert.equal(Object.keys(proof.sources).length, names.length)
    for (const name of names) assert.equal(proof.sources['source/' + name], text.hash(snapshot.files[name]))
  }
}

async function exercise(cwd) {
  const settings = {cwd, jobs: 2, bundle: path.join(dir, 'bin/vox'), toolsFile: path.join(cwd, 'tools.json')}
  for (const key of Object.keys(process.env)) {
    if (/^(ANTT|RATTLE|VOX_)/.test(key)) delete process.env[key]
  }
  await fs.writeFile(settings.toolsFile, JSON.stringify({RATTLE: path.join(cwd, 'missing')}))
  // A test profile can itself live under a checkout of another version.
  await fs.mkdir(path.join(cwd, 'vox'))
  await fs.writeFile(path.join(cwd, 'vox/cli.py'), 'raise SystemExit("unexpected checkout driver")')
  const timings = {}
  async function measure(key, action) {
    const start = performance.now()
    const result = await action()
    timings[key] = (performance.now() - start) / 1000
    return result
  }

  const tool = await measure('setup', () => runner.tools(settings))
  assert(tool.command.startsWith(path.join(cwd, 'runtimes') + path.sep))
  assert.equal(tool.env.VOX_ANTT_IMAGE, path.join(dir, 'runtime/vox-antt-linux-amd64.tar.gz'))
  const service = new Proofs()
  const controller = new AbortController()
  const {signal} = controller
  const setup = await measure('doctor', () => runner.checkSetup(tool, settings, signal))
  assert.match(setup.OxCaml.detail, /5[.]4[.]0[+]ox/)
  assert.match(setup.AnTT.detail, /both kernels/)
  assert.equal(runner.destination(tool), 'bundled Docker')
  const foreign = {...tool, env: {...tool.env, DOCKER_HOST: 'tcp://example.invalid'}}
  delete foreign.env.DOCKER_CONTEXT
  await assert.rejects(runner.checkSetup(foreign, settings, signal), /AnTT .*local Docker socket/)
  const file = 'volume.ml'
  const example = await fs.readFile(path.join(dir, 'example', file), 'utf8')
  const listing = await measure('parse', () =>
    runner.run(tool, settings, ['functions', file, '--stdin'], Buffer.from(example), signal))
  const functions = text.functions(example, listing)
  assert(functions.some(f => f.name === 'limit'))

  async function prove(key, body, reuse) {
    const snapshot = {file, files: {[file]: Buffer.from(body)}}
    const stages = []
    const result = await measure(key, async () => {
      const current = await runner.tools(settings)
      return sources.stage(cwd, snapshot, input =>
        service.check(current, settings, input, 'limit', signal, (_, stage) => stages.push(stage)))
    })
    const proof = protocol.verified(result, snapshot, 'limit')
    assert.deepEqual(proof.scope.included, ['nonnegative', 'correct', 'limit'])
    assert.equal(result.reused, reuse)
    // Vox keeps kernel runs on disk, so a new session finds them too.
    const identical = ['edited', 'restart'].includes(key)
    const stage = identical ? 'reuse' : 'kernels'
    assert.deepEqual(stages, reuse ? ['inputs', 'audit'] : ['inputs', 'compile', stage, 'audit'])
    if (identical) {
      assert.match(result.replaySource, /^[a-f0-9]{64}$/)
      assert.match(proof.work, /Recompiled/)
    } else assert.equal(result.replaySource, undefined)
    assert.equal(proof.statement, 'Ensures correct')
    assert.deepEqual(Object.keys(proof.review.contract.definitions), ['Volume.correct'])
    assert(proof.proof.claims.includes('Code.contract_limit'))
    assert.deepEqual(proof.proof.binaries.map(line => line.split('  ')[1]),
      ['/antt/bin/antt', '/antt/bin/antt-core'])
    const code = await fs.readFile(proof.code)
    assert.equal(proof.proof.sources['source/volume.ml'], text.hash(snapshot.files[file]))
    return {statements: proof.proof.statements, modules: proof.proof.modules, code: text.hash(code),
      object: proof.proof.native['volume.o'], key: result.key, origin: result.replaySource}
  }

  try {
    const expected = await prove('fresh', example, false)
    assert.deepEqual(await prove('repeat', example, true), expected)
    const broken = example.replace('then 100 else level', 'then 99 else level')
    await measure('counterexample', () => assert.rejects(prove('bad', broken, false),
      e => e.diagnostics?.[0]?.code === 'V110' && e.diagnostics[0].inputs[0] === 101 &&
        e.diagnostics[0].observed.value === 99))
    assert.deepEqual(await prove('repair', example, true), expected)
    const edit = example.replace('display (limit 101)', 'display (limit 37)')
    const edited = await prove('edited', edit, false)
    assert.equal(edited.origin, expected.key)
    assert.notEqual(edited.object, expected.object)
    assert.deepEqual(edited.statements, expected.statements)
    assert.deepEqual(edited.modules, expected.modules)
    assert.equal(edited.code, expected.code)

    // Both implementations satisfy the very same theorem. Comparing its type
    // alone would miss the change to the definition that it refers to.
    const changed = await prove('newGoal', example.replace('level > 100', 'level >= 100'), false)
    assert.deepEqual(changed.statements, expected.statements)
    assert.notDeepEqual(changed.modules, expected.modules)
    assert.notEqual(changed.code, expected.code)
    service.dispose()
    const restarted = await prove('restart', example + '(* A new session. *)\n', false)
    assert.equal(restarted.origin, expected.key)
    assert.deepEqual(restarted.modules, expected.modules)
    assert(!('bad' in timings))
    await measure('parallelAndLaw', () => checkExamples(tool, settings, signal))
    console.log(JSON.stringify(timings))
  } finally {
    service.dispose()
  }
}

async function main() {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'Vox private '))
  try {
    await exercise(root)
  } finally {
    await fs.rm(root, {recursive: true, force: true})
  }
}

main().catch(error => { console.error(error); process.exitCode = 1 })
