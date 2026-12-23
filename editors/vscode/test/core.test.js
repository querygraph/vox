'use strict'

const {test} = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {digests} = require('../dev/core')
const {manifest} = require('../core/manifest')

const here = path.join(__dirname, '..')
const json = name => JSON.parse(fs.readFileSync(path.join(here, name)))

test('the copy of the shared core is the one that Rox committed', () => {
  // Change the core in Rox, then run dev/core.js.
  assert.deepEqual(digests(path.join(here, 'core')), json('core.json').files)
})

test('package.json is made from manifest.json and the core', () => {
  assert.deepEqual(json('package.json'), JSON.parse(JSON.stringify(manifest(json('manifest.json')))))
})
