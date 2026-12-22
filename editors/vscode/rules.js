'use strict'

const digest = /^[0-9a-f]{64}$/

// The rules a person has read and approved, kept outside the project so an
// edit to the program can't also edit the approval. Vox compares the rules.
// The saved sources are only for showing what changed.
class Rules {
  constructor(memento) { this.memento = memento }

  key(file, name) { return 'vox.rule:' + JSON.stringify([file, name]) }
  get(file, name) { return this.memento.get(this.key(file, name)) }
  forget(file, name) { return this.memento.update(this.key(file, name), undefined) }

  approve(file, name, review, snapshot) {
    const sources = Object.fromEntries(Object.entries(snapshot.files).map(([f, data]) => [f, data.toString()]))
    return this.memento.update(this.key(file, name),
      {function: review.contract.function, digest: review.digest, sources})
  }
}

const option = rule => rule.function + '=' + rule.digest

// Which files differ from the approved sources, including added and removed ones.
function changes(rule, snapshot) {
  const now = file => snapshot.files[file]?.toString() || ''
  const names = new Set([...Object.keys(rule.sources), ...Object.keys(snapshot.files)])
  return [...names].filter(f => (rule.sources[f] || '') !== now(f)).sort()
    .map(file => ({file, before: rule.sources[file] || '', after: now(file)}))
}

// Accept the driver's answer only for the exact question the editor asked.
function answer(report, request) {
  if (!request) return
  const [name, expected] = request.split('=')
  const review = report.reviews?.[0]
  if (report.reviews?.length !== 1 || review.contract?.function !== name || !digest.test(review.digest) ||
      review.matched !== !!expected || expected && review.digest !== expected) {
    throw Error('Vox did not review the requested rule. Check the Vox executable.')
  }
  return review
}

module.exports = {Rules, option, changes, answer}
