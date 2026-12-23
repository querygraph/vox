'use strict'

const assert = require('node:assert/strict')
const {test} = require('node:test')
const {catalog, completed, run} = require('../typesec')
const {render} = require('../typesecView')
const {hash} = require('../core/text')

function examples() {
  const program = {event: 'example', output: 'ID <script>alert(1)</script> & B', source: 'let () = ()'}
  return [...catalog.keys()].map(name => ({...program, name}))
}

function story() {
  const claims = ['law', 'source_hidden', 'source_order', 'source_decision',
    ...Array.from({length: 78}, (_, i) => 'property' + i)]
  const rejected = (name, code) => ({
    name, event: 'rejected', source: 'correct', edit: 'broken', issue: {code, message: 'wrong result'}})
  const proof = {event: 'proof', kernels: ['new', 'proved'], axioms: [], claims,
    model: hash('model'), files: {'Lib.antt': 'model', 'Spec.antt': 'spec', 'Law.antt': 'law',
      'recall.ml': 'correct', 'verified.ml': 'correct'}}
  return [...examples(), rejected('recall.ml', 'V104'), rejected('verified.ml', 'V103'), proof, {event: 'done'}]
}

test('the TypeSec lesson displays only a full run and escapes native output and errors', () => {
  const result = completed(story())
  const html = render({result, seconds: '42'})
  assert.match(html, /82 claims/)
  assert.match(html, /All 11 examples passed/)
  assert.match(html, /V104/)
  assert.match(html, /V103/)
  assert.match(html, /default-src 'none'/)
  assert.match(html, /&lt;script&gt;/)
  assert.doesNotMatch(html, /<script>/)
  assert.doesNotMatch(render({failure: '</pre><script>'}), /<script>/)
  assert.match(html, /source_hidden/)
  assert.match(html, /command:vox.openTypeSecPolicy/)
  assert.match(html, /Verify search/)
})

test('one native example cannot display a proof or reuse an earlier verdict', async () => {
  const result = completed([examples()[1], {event: 'done'}], 'vox_memory')
  assert.equal(result.proof, undefined)
  assert.doesNotMatch(render({result}), /82 claims|V104|source_hidden/)
  assert.throws(() => completed(story(), 'vox_memory'))
  await assert.rejects(run({}, '../../bin/vox'), /Unknown TypeSec/)
})

test('reject missing checks, changed models, different edits and added axioms', () => {
  const edits = [
    events => events.pop(),
    events => events.shift(),
    events => { events[1] = events[0] },
    events => { events.at(-2).kernels.pop() },
    events => { events.at(-2).axioms.push('sorry') },
    events => { events.at(-2).claims[1] = 'somethingElse' },
    events => { events.at(-2).files['Lib.antt'] += '!' },
    events => { events.at(-3).source = 'wrong input' },
    events => { events.at(-4).issue.code = 'V201' }
  ]
  for (const edit of edits) {
    const events = story()
    edit(events)
    assert.throws(() => completed(events), /Incomplete TypeSec/)
  }
})
