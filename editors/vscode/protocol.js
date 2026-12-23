'use strict'

// Which reports count as a proof. The editor and its tests share this reader.
const path = require('node:path')
const {hash} = require('./core/text')

function description(fn, rules) {
  if (fn.outside) return 'Outside the proof'
  if (!fn.claims.length) return 'No direct claim'
  const terms = []
  for (const [key, title] of [['requires', 'Requires'], ['ensures', 'Ensures'],
    ['ensures_each', 'Each result satisfies'], ['same_as', 'Same result as'],
    ['first', 'First match'], ['invariant', 'Invariant'], ['test', 'Tests']]) {
    if (rules?.[key]) terms.push(title + ' ' + rules[key].name)
  }
  const labels = {safe: 'Safety', check: 'Property', proof: 'Handwritten proof',
    law: 'Authored law', linked: 'Linked law', calls: 'Call conditions',
    lifted: 'Batch property', entry: 'Validated call', contract: 'Contract'}
  if (terms.length && !terms.some(t => !t.startsWith('Requires '))) terms.push('Safety under this condition')
  return terms.join(' · ') || fn.claims.map(c => labels[c.kind] || c.kind).join(', ')
}

// OxCaml names a compilation unit after its file.
const unit = file => file[0].toUpperCase() + file.slice(1, -3)

// The rule behind a proof, only if Vox described the function in question.
function reviewed(report, name) {
  if (report.reviews === undefined) return
  const [review] = report.reviews
  if (report.reviews.length !== 1 || review.contract?.function !== name || !/^[0-9a-f]{64}$/.test(review.digest)) {
    throw Error('Vox described another rule. Check the Vox executable.')
  }
  return review
}

function verified(report, snapshot, name) {
  const proof = report.evidence
  const target = report.files?.find(unit => unit.role === 'client' && unit.file === snapshot.file)
  const scope = proof?.selections?.[target?.unit]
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
  const from = report.replaySource
  if (from !== undefined && (report.reused || typeof from !== 'string' || !/^[0-9a-f]{64}$/.test(from) ||
      from === report.key)) {
    throw Error('Inconsistent proof reuse information. Please retry.')
  }
  const work = report.reused ? 'Reused proof' : from ? 'Recompiled · identical AnTT proof' : 'Fresh check'
  return {name, target, scope, proof, report, confirmed, statement, work,
    review: reviewed(report, unit(snapshot.file) + '.' + name),
    code: path.join(proof.directory, 'Code.antt')}
}

module.exports = {description, unit, verified}
