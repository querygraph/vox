'use strict'

// Only names in this catalog can reach the packaged demonstration.
const path = require('node:path')
const readline = require('node:readline')
const {cancel} = require('./core/process')
const {hash} = require('./core/text')
const runner = require('./runner')

const catalog = new Map([
  ['memory_agent', 'Guard a memory tool'],
  ['vox_memory', 'Return the first visible match'],
  ['memory_consolidation', 'Consolidate memories'],
  ['core_capability', 'Mint a capability'],
  ['rbac_agent', 'Assign roles to an agent'],
  ['odrl_agent', 'Check an ODRL policy'],
  ['provider_integrations', 'Use offline WorkOS and Arcade fixtures'],
  ['company_graph_grust_sail', 'Query a company graph'],
  ['graph_policy_schema', 'Check the graph schema'],
  ['did_messaging', 'Send a local DID message'],
  ['typedid_agent_communications', 'Exchange messages between agents']
])

const edits = new Map([['recall.ml', 'V104'], ['verified.ml', 'V103']])
const files = ['verified.ml', 'recall.ml', 'Spec.antt', 'Law.antt', 'Lib.antt']

// A partial run, a successful native build and a closed stream are each
// insufficient evidence. Publish proof links only after all checks pass.
function completed(events, example) {
  const check = ok => { if (!ok) throw Error('Incomplete TypeSec results. Reinstall the Vox extension.') }
  const native = events.filter(e => e.event === 'example')
  const expected = example ? [example] : [...catalog.keys()]
  check(native.length === expected.length && native.every((e, i) =>
    e.name === expected[i] && e.source && e.output))
  const rejected = events.filter(e => e.event === 'rejected')
  const proofs = events.filter(e => e.event === 'proof')
  check(events.at(-1)?.event === 'done' && events.filter(e => e.event === 'done').length === 1)
  if (example) {
    check(catalog.has(example) && !rejected.length && !proofs.length)
    return {native, rejected}
  }
  const [proof] = proofs
  check(proofs.length === 1 && proof.kernels?.join(',') === 'new,proved' &&
    proof.axioms?.length === 0 && proof.claims?.length === 82 && new Set(proof.claims).size === 82 &&
    ['law', 'source_hidden', 'source_order', 'source_decision'].every(name => proof.claims.includes(name)) &&
    files.every(name => typeof proof.files?.[name] === 'string') && hash(proof.files['Lib.antt']) === proof.model)
  check(rejected.length === edits.size && [...edits].every(([name, code]) =>
    rejected.some(e => e.name === name && e.issue?.code === code && e.source === proof.files[name] &&
      e.edit && e.edit !== e.source)))
  return {native, rejected, proof}
}

async function run(options, example, signal, progress) {
  if (example !== undefined && !catalog.has(example)) throw Error('Unknown TypeSec example.')
  // Always use the matching packaged driver and sources. The user's
  // choice of interpreter and AnTT destination continues to apply.
  const tool = await runner.tools({...options, executable: ''})
  const program = path.join(path.dirname(options.bundle), '..', 'example', 'typesec.py')
  const args = ['--json', '-j', String(options.jobs)]
  if (example) args.push('--example', example)
  const command = {...tool, args: ['-I', '-B', '-S', program]}
  signal.throwIfAborted()
  const child = runner.launch(command, options, args)
  const stop = () => cancel(child)
  signal.addEventListener('abort', stop, {once: true})
  try {
    child.stdin.end()
    const events = []
    let errors = '', invalid
    child.stderr.setEncoding('utf8')
    child.stderr.on('data', text => { errors = (errors + text).slice(-4096) })
    const lines = readline.createInterface({input: child.stdout, crlfDelay: Infinity})
    lines.on('line', line => {
      try {
        const event = JSON.parse(line)
        events.push(event)
        if (event.event === 'step') progress(event.message)
        if (event.event === 'example') progress(catalog.get(event.name))
      } catch (error) {
        invalid = error
        stop()
      }
    })
    const status = await new Promise((resolve, reject) => {
      child.once('error', reject)
      child.once('close', resolve)
    })
    signal.throwIfAborted()
    if (invalid) throw invalid
    if (status !== 0) throw Error(errors.trim() || 'TypeSec exited before completing the demo.')
    return completed(events, example)
  } finally {
    signal.removeEventListener('abort', stop)
  }
}

module.exports = {catalog, files, completed, run}
