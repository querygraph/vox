'use strict'

// Pure transformations shared by the editor and its tests.
const crypto = require('node:crypto')
const path = require('node:path')

const hash = data => crypto.createHash('sha256').update(data).digest('hex')

function functions(text, data) {
  const bytes = Buffer.from(text)
  if (data.format !== 'vox-functions-1' || data.proof !== false || data.source !== hash(bytes)) {
    throw Error('The parser returned a different source. Check the Vox executable.')
  }
  // OxCaml offsets are UTF-8 bytes. VS Code uses UTF-16 code units.
  let start = 0, offset = 0
  function advance(to) {
    if (!Number.isSafeInteger(to) || to < start || to > bytes.length || (bytes[to] & 192) === 128) {
      throw Error('Invalid source position from the Vox parser.')
    }
    offset += bytes.toString('utf8', start, to).length
    start = to
    return offset
  }
  return data.functions.map(f => {
    const from = advance(f.bytes[0]), nameStart = advance(f.nameBytes[0])
    const nameEnd = advance(f.nameBytes[1]), end = advance(f.bytes[1])
    if (text.slice(nameStart, nameEnd) !== f.name) throw Error('Function name and source disagree.')
    return {name: f.name, from, end, nameStart, nameEnd}
  })
}

function atSelection(items, start, end) {
  const containing = items.filter(f => f.from <= start && end <= f.end)
  if (containing.length === 1) return containing[0]
  const touched = items.filter(f => start < f.end && end > f.from)
  return touched.length === 1 ? touched[0] : undefined
}

function location(line, column, text) {
  const lines = text.split('\n')
  const index = Math.max(0, Math.min(lines.length - 1, line - 1))
  const bytes = Buffer.from(lines[index])
  return [index, bytes.toString('utf8', 0, Math.max(0, Math.min(bytes.length, column))).length]
}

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
  // Vox can only review a promise that a caller can see.
  const reviewable = confirmed && fn.public === true && !!fn.promise
  return {name, target, scope, proof, report, confirmed, statement, work, reviewable,
    code: path.join(proof.directory, 'Code.antt')}
}

module.exports = {hash, functions, atSelection, location, description, unit, verified}
