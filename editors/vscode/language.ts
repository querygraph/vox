// What the shared editor needs to know about OxCaml and Vox. protocol.ts
// decides what counts as a proof. This file only presents its answer.
import path from 'node:path'
import type {Adapter, Problem, Result, Rule, Snapshot, Verdict} from './core/types.ts'
import {Proofs} from './proofs.ts'
import * as protocol from './protocol.ts'
import type {Diagnostic, FileCheck, Judged, Outline, Refused, VoxError} from './report.ts'
import {rows, ruleRows} from './rows.ts'
import * as runner from './runner.ts'
import * as sources from './sources.ts'

// Only a concrete input shows that code is wrong. An open proof doesn't.
const outcomes: Record<string, [Verdict, string]> = {
  V110: ['refuted', 'Counterexample'],
  V302: ['open', 'Not proved'],
  V303: ['open', 'Needs a written proof'],
  V402: ['open', 'The proof budget ran out'],
  V201: ['unknown', 'Unsupported code'],
  V202: ['unknown', 'The file does not compile']
}

type Seen = Pick<Snapshot, 'file' | 'files'>

function failed(diagnostics: Diagnostic[], snapshot: Seen, id: string): Result<Judged> {
  const [verdict, sentence] = outcomes[diagnostics[0].code] || ['unknown', 'Check incomplete']
  const issues = diagnostics.map(d => ({message: d.message, code: d.code, severe: true,
    place: Object.hasOwn(snapshot.files, d.path) && Array.isArray(d.span) ? {file: d.path, span: d.span} : undefined}))
  return {functions: {[id]: {verdict, sentence, place: issues[0].place, facts: {code: diagnostics[0].code}}},
    problems: issues.filter((issue): issue is typeof issue & Problem => issue.place !== undefined),
    rows: [...issues.map(({message, code, place}) => ({label: message, icon: 'error', detail: code, place})),
      {label: 'Show details', icon: 'output', run: 'showOutput'}]}
}

function read(report: FileCheck | Refused, snapshot: Seen, id: string): Result<Judged> {
  if ('diagnostics' in report) return failed(report.diagnostics, snapshot, id)
  const result = protocol.verified(report, sources.proved(snapshot), id)
  const {confirmed, statement, work, review, target, fn, scope, code} = result
  return {functions: {[id]: {verdict: confirmed ? 'proved' : 'partial', sentence: statement, review, report, code,
    place: {file: target.file, span: fn.span},
    facts: {work, reused: report.reused, replaySource: report.replaySource,
      included: scope.included, outside: scope.outside}}},
  problems: [], rows: rows(result)}
}

// Null says that there is no telling. The proof failed, or Vox can't describe the rule.
function rule(result: Result<Judged>, id: string): Rule | null | undefined {
  const {review, report} = result.functions[id]
  if (!report || report.unreviewed) return null
  if (!review) return
  const {promise, definitions} = review.contract
  return {digest: review.digest, title: promise, rows: ruleRows(review, report),
    contract: {promise, definitions: Object.keys(definitions).sort()}}
}

export function create(proofs = new Proofs()) {
  return {
    id: 'vox', name: 'Vox', extension: '.ml', read, rule,

    async outline({file, text, options, signal}) {
      const tool = await runner.tools(options)
      const data = await runner.run<Outline>(tool, options, ['functions', file, '--stdin'], text, signal)
      if (data.format !== 'vox-functions-1') throw Error('This extension needs another version of Vox.')
      return data
    },

    capture: sources.capture,
    agrees: sources.agrees,
    // The project file says which libraries each module uses.
    affectsOutline: (filename: string) => path.basename(filename) === sources.PLAN,

    async check({snapshot, id, options, signal, progress}) {
      const tool = await runner.tools(options)
      progress('Using AnTT · ' + runner.destination(tool))
      try {
        return await sources.stage(options.cwd, snapshot, file =>
          proofs.check(tool, options, file, id, signal, progress))
      } catch (error) {
        const {diagnostics} = error as VoxError
        if (!diagnostics) throw error
        return {diagnostics}
      }
    },

    async setup({options, signal, progress}) {
      const tool = await runner.tools(options)
      progress('Testing OxCaml and AnTT · ' + runner.destination(tool))
      const checks = await runner.checkSetup(tool, options, signal)
      return Object.entries(checks).map(([label, {detail}]) => ({label, icon: 'pass', detail}))
    },
    example: 'example/volume.ml',

    dispose: () => proofs.dispose()
  } satisfies Adapter<Outline, FileCheck | Refused, Judged>
}
