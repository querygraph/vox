import type {Place, Row} from './core/types.ts'
import {description} from './protocol.ts'
import type {Verified} from './protocol.ts'
import type {FileCheck, Review, Span} from './report.ts'

const place = (file: string, span: Span): Place => ({file, span})
// A library with contracts has a report of its own.
const units = (report: FileCheck) => [...(report.libraries || []).flatMap(library => library.files), ...report.files]

// The definitions a person has to read before approving the promise.
export function ruleRows(review: Review, report: FileCheck): Row[] {
  const {contract} = review
  const definitions = Object.keys(contract.definitions).sort().map((label): Row => {
    const [unit, name] = label.split('.')
    const file = units(report).find(f => f.unit === unit)
    const fn = file?.functions.find(f => f.name === name)
    return {label, icon: 'symbol-boolean', detail: fn ? 'Line ' + fn.span[0][0] : '', place: file && fn && place(file.file, fn.span)}
  })
  return [...definitions,
    ...Object.keys(contract.types).sort().map(label => ({label, icon: 'symbol-enum', detail: 'Type'})),
    {label: 'Copy the option for a build', icon: 'copy', detail: '--review', run: 'copyReview'}]
}

function scopeRows({report, proof}: Verified): Row[] {
  const included: Row[] = [], outside: Row[] = []
  for (const unit of report.files) {
    const rules = unit.role === 'client' ? proof.contracts : proof.dependency?.contracts
    for (const fn of unit.functions.filter(f => !f.outside)) {
      included.push({label: unit.unit + '.' + fn.name, icon: fn.claims.length ? 'pass' : 'circle-outline',
        detail: description(fn, rules?.[fn.name]), place: place(unit.file, fn.span),
        tooltip: [unit.file + ' · line ' + fn.span[0][0], ...fn.claims.map(c => c.claim)].join('\n')})
    }
    for (const item of proof.selections?.[unit.unit]?.outside || []) {
      outside.push({label: item.name || item.kind || '', icon: 'circle-slash',
        detail: unit.file + ' · ' + item.span[0][0], place: place(unit.file, item.span)})
    }
  }
  return [{label: 'In scope', icon: 'symbol-function', children: included, open: true},
    ...(outside.length ? [{label: 'Outside the proof', icon: 'eye-closed', children: outside, open: true}] : [])]
}

function conditions({proof, target, name}: Verified): Row[] {
  const required = proof.contracts?.[name]?.requires
  return [
    ...(required ? [{label: required.name, icon: 'symbol-boolean', detail: 'Required from the caller',
      place: place(required.file || target.file, required.span)}] : []),
    ...(proof.callbacks ? [{label: 'Callbacks', icon: 'info', detail: 'Pure, total and deterministic'}] : []),
    ...(proof.parallel ? [{label: 'Parallel runtime', icon: 'info', detail: 'Subject to the scheduler contract'}] : []),
    ...(proof.wraps?.length ? [{label: 'Explicit modular arithmetic', icon: 'info', detail: String(proof.wraps.length)}] : [])]
}

export function rows(result: Verified): Row[] {
  const {scope, target, report, work} = result
  const assumed = conditions(result)
  return [
    ...(report.unreviewed ? [{label: 'Vox cannot show this rule for review', icon: 'warning', detail: report.unreviewed}] : []),
    ...scopeRows(result),
    ...(assumed.length ? [{label: 'Conditions', icon: 'info', children: assumed, open: true}] : []),
    ...(scope.exports?.length ? [{label: 'Public interface', icon: 'symbol-interface', children: scope.exports.map(e =>
      ({label: e.name, icon: e.included ? 'symbol-method' : 'eye-closed',
        detail: e.included ? 'In scope' : 'Outside the proof', place: place(target.file + 'i', e.span)}))}] : []),
    {label: 'Open generated AnTT', icon: 'go-to-file', detail: 'Two kernels · no axioms · ' + work, run: 'openProof'}]
}
