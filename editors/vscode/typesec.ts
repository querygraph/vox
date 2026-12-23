// The TypeSec lesson. It runs the released programs in a folder of its own, and asks Vox about the
// policy that they share. Only names in this catalog can reach the packaged programs.
import fs from 'node:fs/promises'
import os from 'node:os'
import path from 'node:path'
import * as core from './core/process.ts'
import type {Options} from './core/types.ts'
import type {Diagnostic, Evidence, FileCheck, VoxError} from './report.ts'
import * as runner from './runner.ts'

export interface Edit {name: string, title: string, rule: string, before: string, after: string}
export interface Program {name: string, output: string, source: string}
export interface PolicyProof {rules: string[], kernels: string[], source: string}
export interface Rejected extends Edit {source: string, edit: string, issue: Diagnostic}
export interface Lesson {native: Program[], rejected: Rejected[], proof?: PolicyProof}
type Report = (message: string) => void

export const catalog = new Map([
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

export const POLICY = 'policy.ml'
const vault = `Reader write denied
Public listing returned B, C and one redacted stub
Public text search returned B, with or without A
Internal text search returned A
Inline, fresh and pooled searches agree
`
export const rules = ['labels_agree', 'verdict_agrees', 'disclosure_agrees', 'finds_what_is_allowed']

// Each edit breaks one rule. Vox has to refuse it for that reason.
export const edits: Edit[] = [
  {name: 'leak', title: 'Show a note that is too secret', rule: 'finds_what_is_allowed',
    before: 'match disclosure within false with', after: 'match disclosure true false with'},
  {name: 'hint', title: 'Tell a searcher that a hidden note matched', rule: 'disclosure_agrees',
    before: '| false, false -> Suppress', after: '| false, false -> Redact'}
]

export function edited(source: string, {before, after}: Pick<Edit, 'before' | 'after'>) {
  if (source.split(before).length !== 2) throw Error('An edit of the lesson no longer applies. Reinstall the Vox extension.')
  return source.replace(before, () => after)
}

export function proved(report: {proof: boolean, evidence?: Partial<Evidence>}) {
  const {claims, kernels, axioms} = report.evidence || {}
  const names = (claims || []).map(claim => claim.replace(/^Code\.check_/, ''))
  if (!report.proof || kernels?.join() !== 'new,proved' || axioms?.length !== 0 ||
      names.length !== rules.length || !rules.every(rule => names.includes(rule))) {
    throw Error('Incomplete proof of the TypeSec policy.')
  }
  return {rules, kernels}
}

export function refused(edit: Edit, error: VoxError | undefined) {
  const issue = error?.diagnostics?.[0]
  if (issue?.code !== 'V302' || !issue.message.includes(edit.rule)) {
    throw error || Error('Vox accepted a broken policy.')
  }
  return issue
}

async function programs(tool: runner.Tool, options: Options, root: string, names: string[], signal: AbortSignal, progress: Report) {
  const example = path.join(options.extension, 'example'), home = path.join(root, 'typesec')
  const run = async (command: string, args: string[], input = '') => {
    const {status, out, err} = await core.run({command, args, cwd: home, env: tool.env}, input, signal)
    if (status !== 0) throw Error((out + '\n' + err).trim().slice(-3000) || path.basename(command) + ' failed.')
    return out
  }
  await fs.mkdir(home)
  await run('tar', ['xzf', path.join(example, 'typesec.tar.gz'), '-C', root])
  // Dune prefers this copy to an installed Aurox.
  await fs.cp(path.join(example, 'aurox'), path.join(home, 'aurox'), {recursive: true})
  progress('Compiling TypeSec 1.1.0 and Aurox')
  const targets = names.map(name => `examples/${name}/${name}.exe`)
  const snapshot = names.includes('vox_memory') ? ['vox/test/snapshot.exe'] : []
  await run('dune', ['build', '--root', '.', '--cache=disabled', '--profile=release', '-j', String(options.jobs), ...targets, ...snapshot])
  const built = (name: string) => path.join(home, '_build/default', name)
  for (const name of snapshot) await run(built(name), [])
  const results: Program[] = []
  for (const name of names) {
    progress(catalog.get(name)!)
    const output = await run(built(`examples/${name}/${name}.exe`), [])
    const [expected, found] = name === 'vox_memory' ? [vault, output] : [
      await fs.readFile(path.join(home, 'examples/expected', name + '.out'), 'utf8'),
      await run('/bin/sh', ['examples/normalize.sh'], output)]
    if (found !== expected) throw Error('Unexpected output from ' + name)
    results.push({name, output, source: await fs.readFile(path.join(home, 'examples', name, name + '.ml'), 'utf8')})
  }
  return results
}

async function policy(tool: runner.Tool, options: Options, root: string, signal: AbortSignal, progress: Report) {
  const source = await fs.readFile(path.join(options.extension, 'example', POLICY), 'utf8')
  const cwd = path.join(root, 'policy'), file = path.join(cwd, POLICY)
  await fs.mkdir(cwd)
  const check = async (text: string) => {
    await fs.writeFile(file, text)
    return runner.run<FileCheck>(tool, {...options, cwd}, ['check', POLICY, '-j', String(options.jobs)], undefined, signal)
  }
  progress('Checking the policy in both AnTT kernels')
  const proof = proved(await check(source))
  progress('Checking two broken policies')
  const rejected: Rejected[] = []
  for (const edit of edits) {
    const text = edited(source, edit)
    const error = await check(text).then(() => undefined, (error: VoxError) => error)
    signal.throwIfAborted()
    rejected.push({...edit, source, edit: text, issue: refused(edit, error)})
  }
  return {proof: {...proof, source}, rejected}
}

export async function run(options: Options, example: string | undefined, signal: AbortSignal, progress: Report): Promise<Lesson> {
  if (example !== undefined && !catalog.has(example)) throw Error('Unknown TypeSec example.')
  const tool = await runner.tools(options)
  // An extension host can come from a shell with another switch, which Dune would prefer to PATH.
  for (const key of Object.keys(tool.env)) if (/^(OPAM|OCAML|CAML_LD)/.test(key)) delete tool.env[key]
  tool.env.TYPESEC_VOX = '1'
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'vox-typesec-'))
  try {
    const native = await programs(tool, options, root, example ? [example] : [...catalog.keys()], signal, progress)
    return {native, rejected: [], ...(example ? {} : await policy(tool, options, root, signal, progress))}
  } finally {
    await fs.rm(root, {recursive: true, force: true, maxRetries: 3})
  }
}
