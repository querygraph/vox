'use strict'

const {test} = require('node:test')
const assert = require('node:assert/strict')
const path = require('node:path')
const os = require('node:os')
const fs = require('node:fs/promises')
const api = require('../protocol')
const snapshots = require('../snapshots')
const runner = require('../runner')

test('OCaml byte offsets reach the exact editor columns', () => {
  const text = '(* 🙂 *) let f n = n\r\nlet long x = x'
  const b = Buffer.from(text)
  const from = b.indexOf('let'), start = b.indexOf('f n'), next = b.indexOf('let long')
  const outline = {format: 'vox-functions-1', source: api.hash(b), proof: false,
    functions: [{name: 'f', bytes: [from, next - 2], nameBytes: [start, start + 1]},
      {name: 'long', bytes: [next, b.length], nameBytes: [next + 4, next + 8]}]}
  const items = api.functions(text, outline)
  assert.equal(items[0].nameStart, text.indexOf('f n'))
  assert.equal(items[1].end, text.length)
  assert.deepEqual(api.location(1, start, text), [0, text.indexOf('f n')])
  assert.equal(api.atSelection(items, 0, text.length), undefined)
  assert.equal(api.atSelection(items, items[0].nameStart, items[0].end).name, 'f')
  assert.equal(api.atSelection(items, items[1].from, items[1].from).name, 'long')
  assert.throws(() => api.functions(text + ' ', outline), /different source/)
  outline.functions[0].bytes[0] = 4
  assert.throws(() => api.functions(text, outline), /Invalid source position/)
})

test('never upgrade a missing claim, changed source or different selection to green', () => {
  const source = Buffer.from('let f n = n')
  const snapshot = {file: 'a.ml', files: {'a.ml': source}}
  const fn = {name: 'f', claims: []}
  const scope = {request: 'f', roots: [{name: 'f'}], included: ['f'], outside: []}
  const proof = {kernels: ['new', 'proved'], axioms: [], directory: '/tmp/proof',
    sources: {'source/a.ml': api.hash(source)}, selections: {A: scope}, claims: ['Code.safe_f']}
  const report = {format: 'vox-file-check-1', proof: true, evidence: proof,
    files: [{unit: 'A', role: 'client', file: 'a.ml', functions: [fn]}]}
  const verify = () => api.verified(report, snapshot, 'f')
  assert.equal(verify().confirmed, false)
  fn.claims = [{kind: 'safe', claim: 'Code.safe_f'}]
  assert.equal(verify().confirmed, true)
  assert.equal(verify().statement, 'Safety')
  assert.equal(verify().work, 'Fresh check')
  report.replaySource = 'a'.repeat(64)
  assert.match(verify().work, /Recompiled/)
  report.reused = true
  assert.throws(verify, /reuse/)
  report.replaySource = undefined
  assert.equal(verify().work, 'Reused proof')
  report.reused = false
  proof.axioms = ['assumed']
  assert.throws(verify, /both AnTT/)
  proof.axioms = []
  scope.request = 'g'
  assert.throws(verify, /both AnTT/)
  scope.request = 'f'
  snapshot.files['a.ml'] = Buffer.from('let f n = 1')
  assert.throws(verify, /snapshot/)
})

test('snapshot includes changed companions, rejects traversal and cleans up on failure', async t => {
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'Vox editor '))
  t.after(() => fs.rm(dir, {recursive: true, force: true}))
  const file = path.join(dir, 'demo.ml')
  await fs.writeFile(file, 'original')
  const open = p => p === file ? {text: 'updated', dirty: true} : undefined
  const data = {source: api.hash('updated')}
  const previous = await snapshots.capture(file, data, open)
  assert.equal(previous.dirty, true)
  assert.equal(previous.files['demo.ml'].toString(), 'updated')
  await fs.writeFile(file + 'i', 'val f : int -> int')
  const now = await snapshots.capture(file, data, open)
  assert.equal(snapshots.same(previous, now), false)
  await assert.rejects(snapshots.capture(file, {...data, using: ['../other.ml']}, open))
  // Each library of the project travels with the file that uses it.
  const plan = '{"modules":[{"file":"demo.ml","using":["base.ml","rate.ml"]}]}'
  await fs.writeFile(path.join(dir, 'vox.project.json'), plan)
  await fs.writeFile(path.join(dir, 'base.ml'), 'let b = 1')
  const graph = {...data, manifest: api.hash(plan), using: ['base.ml', 'rate.ml']}
  await assert.rejects(snapshots.capture(file, graph, open), {code: 'ENOENT'})
  await fs.writeFile(path.join(dir, 'rate.ml'), 'let r = 1')
  const linked = await snapshots.capture(file, graph, open)
  assert.deepEqual(Object.keys(linked.files), ['demo.ml', 'demo.mli', 'base.ml', 'rate.ml'])
  assert.equal(snapshots.same(linked, {...linked, plan: Buffer.from(plan + ' ')}), false)
  await snapshots.withSources(dir, linked, async args => {
    assert.equal(args.length, 1)
    assert.equal(await fs.readFile(path.join(path.dirname(args[0]), 'vox.project.json'), 'utf8'), plan)
  })
  let input
  await assert.rejects(snapshots.withSources(dir, now, async args => {
    input = args[0]
    assert.equal(await fs.readFile(input, 'utf8'), 'updated')
    throw Error('failure')
  }), /failure/)
  await assert.rejects(fs.stat(input), {code: 'ENOENT'})
  assert.equal(await fs.readFile(file, 'utf8'), 'original')
})

test('cancel an external process without leaving the child running', async () => {
  const tool = {command: process.execPath, args: ['-e', 'setInterval(() => {}, 1000)', '--'], env: process.env}
  const abort = new AbortController()
  const check = runner.run(tool, {cwd: os.tmpdir()}, [], undefined, abort.signal)
  setTimeout(() => abort.abort(), 40)
  await assert.rejects(check, {name: 'AbortError'})
})

test('local tools never inherit an old remote destination', async t => {
  const cwd = await fs.mkdtemp(path.join(os.tmpdir(), 'Vox config '))
  t.after(() => fs.rm(cwd, {recursive: true, force: true}))
  const toolsFile = path.join(cwd, 'tools.json')
  const previous = {...process.env}
  t.after(() => { process.env = previous })
  process.env.ANTT_SSH = 'another-host'
  process.env.ANTT_DOCKER = '/remote/docker'
  await fs.writeFile(toolsFile, JSON.stringify({ANTT_CONTAINER: 'local'}))
  const {env} = await runner.tools({cwd, toolsFile})
  assert.equal(env.ANTT_CONTAINER, 'local')
  assert.equal(env.ANTT_DOCKER, undefined)
  assert.equal(env.ANTT_SSH, undefined)
  await fs.writeFile(toolsFile, JSON.stringify({ANTT_SSH: 'trusted', ANTT_DOCKER: '/tool'}))
  const remote = await runner.tools({cwd, toolsFile})
  assert.equal(remote.env.ANTT_SSH, 'trusted')
  assert.equal(remote.env.ANTT_DOCKER, '/tool')
})

test('report tool errors even when no source span is available', async () => {
  const script = 'console.log(JSON.stringify({proof:false,code:"V501",error:"missing checker"})); process.exitCode=2'
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const check = runner.run(tool, {cwd: os.tmpdir()}, [], undefined, new AbortController().signal)
  await assert.rejects(check, {code: 'V501', message: /missing checker/})
})
