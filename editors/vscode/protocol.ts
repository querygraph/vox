// Which reports count as a proof. The editor and its tests share this reader.
import path from 'node:path'
import {hash} from './core/text.ts'
import type {Snapshot} from './core/types.ts'
import type {CheckedFunction, Evidence, FileCheck, Review, RuleKind, Rules, Scope, Unit} from './report.ts'

const RULES: [RuleKind, string][] = [['requires', 'Requires'], ['ensures', 'Ensures'],
  ['ensures_each', 'Each result satisfies'], ['same_as', 'Same result as'],
  ['first', 'First match'], ['invariant', 'Invariant'], ['test', 'Tests']]
const LABELS: Record<string, string> = {safe: 'Safety', check: 'Property', proof: 'Handwritten proof',
  law: 'Authored law', linked: 'Linked law', calls: 'Call conditions',
  lifted: 'Batch property', entry: 'Validated call', contract: 'Contract'}

export function description(fn: Pick<CheckedFunction, 'claims' | 'outside'>, rules?: Rules) {
  if (fn.outside) return 'Outside the proof'
  if (!fn.claims.length) return 'No direct claim'
  const terms: string[] = []
  for (const [key, title] of RULES) {
    const rule = rules?.[key]
    if (rule) terms.push(title + ' ' + rule.name)
  }
  if (terms.length && !terms.some(t => !t.startsWith('Requires '))) terms.push('Safety under this condition')
  return terms.join(' · ') || fn.claims.map(c => LABELS[c.kind] || c.kind).join(', ')
}

/** OxCaml names a compilation unit after its file. */
export const unit = (file: string) => file[0].toUpperCase() + file.slice(1, -3)

/** A report that is about the function in question and these exact files. */
export interface Verified {
  name: string
  target: Unit
  fn: CheckedFunction
  scope: Scope
  proof: Evidence
  report: FileCheck
  confirmed: boolean
  statement: string
  work: string
  review?: Review
  /** The generated AnTT. */
  code: string
}

// The rule behind a proof, only if Vox described the function in question.
function reviewed(report: FileCheck, name: string) {
  if (report.reviews === undefined) return
  const [review] = report.reviews
  if (report.reviews.length !== 1 || review.contract?.function !== name || !/^[0-9a-f]{64}$/.test(review.digest)) {
    throw Error('Vox described another rule. Check the Vox executable.')
  }
  return review
}

// The types say what a report should have. It comes from another program, so look before trusting them.
export function verified(report: FileCheck, snapshot: Pick<Snapshot, 'file' | 'files'>, name: string): Verified {
  const proof: Evidence | undefined = report.evidence
  const files: Unit[] | undefined = report.files
  const target = files?.find(unit => unit.role === 'client' && unit.file === snapshot.file)
  const scope = target && proof?.selections?.[target.unit]
  if (report.format !== 'vox-file-check-1' || report.proof !== true ||
      proof?.kernels?.join(',') !== 'new,proved' || proof?.axioms?.length !== 0 ||
      !target || scope?.request !== name || scope.roots?.length !== 1 ||
      scope.roots[0].name !== name || !scope.included.includes(name)) {
    throw Error('Vox did not confirm the requested function with both AnTT kernels.')
  }
  const inputs = Object.entries(snapshot.files)
  if (Object.keys(proof.sources).length !== inputs.length ||
      !inputs.every(([file, data]) => proof.sources['source/' + file] === hash(data))) {
    throw Error('The proof input differs from the editor snapshot. Please retry.')
  }
  const fn = target.functions.find(f => f.name === name && !f.outside)
  if (!fn) throw Error('Missing verification result for ' + name)
  const direct = fn.claims.filter(c => c.kind !== 'law' && c.kind !== 'calls')
  const confirmed = direct.length > 0 && direct.every(c => proof.claims.includes(c.claim))
  const statement = description(fn, proof.contracts?.[name])
  const from: unknown = report.replaySource
  if (from !== undefined && (report.reused || typeof from !== 'string' || !/^[0-9a-f]{64}$/.test(from) ||
      from === report.key)) {
    throw Error('Inconsistent proof reuse information. Please retry.')
  }
  const work = report.reused ? 'Reused proof' : from ? 'Recompiled · identical AnTT proof' : 'Fresh check'
  return {name, target, fn, scope, proof, report, confirmed, statement, work,
    review: reviewed(report, unit(snapshot.file) + '.' + name),
    code: path.join(proof.directory, 'Code.antt')}
}
