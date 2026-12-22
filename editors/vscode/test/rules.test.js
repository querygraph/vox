'use strict'

const {test} = require('node:test')
const assert = require('node:assert/strict')
const {Rules, option, changes, answer} = require('../rules')

const a = 'a'.repeat(64), b = 'b'.repeat(64)
const review = (digest, matched) => ({digest, matched, contract: {function: 'Privacy.search'}})
const snapshot = text => ({files: {'privacy.ml': Buffer.from(text)}})

test('an approval belongs to one function in one file and survives until it is forgotten', async () => {
  const saved = new Map()
  const rules = new Rules({get: k => saved.get(k), update: async (k, v) => { saved.set(k, v) }})
  await rules.approve('/x/privacy.ml', 'search', review(a, false), snapshot('old'))
  const rule = rules.get('/x/privacy.ml', 'search')
  assert.equal(option(rule), 'Privacy.search=' + a)
  assert.equal(rules.get('/x/privacy.ml', 'other'), undefined)
  assert.equal(rules.get('/y/privacy.ml', 'search'), undefined)
  assert.deepEqual(changes(rule, snapshot('old')), [])
  assert.deepEqual(changes(rule, {files: {'privacy.ml': Buffer.from('new'), 'privacy.mli': Buffer.from('api')}}),
    [{file: 'privacy.ml', before: 'old', after: 'new'}, {file: 'privacy.mli', before: '', after: 'api'}])
  await rules.forget('/x/privacy.ml', 'search')
  assert.equal(rules.get('/x/privacy.ml', 'search'), undefined)
})

test('accept a review only for the function and digest requested', () => {
  assert.equal(answer({}, undefined), undefined)
  assert.equal(answer({reviews: [review(a, false)]}, 'Privacy.search').digest, a)
  assert.equal(answer({reviews: [review(a, true)]}, 'Privacy.search=' + a).matched, true)
  for (const [reviews, request] of [
    [undefined, 'Privacy.search'], [[], 'Privacy.search'],
    [[review(a, false)], 'Privacy.other'], [[review('short', false)], 'Privacy.search'],
    [[review(b, true)], 'Privacy.search=' + a], [[review(a, false)], 'Privacy.search=' + a],
    [[review(a, false), review(a, false)], 'Privacy.search']]) {
    assert.throws(() => answer({reviews}, request), /requested rule/)
  }
})
