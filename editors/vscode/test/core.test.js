'use strict'

const {test} = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {hash} = require('../core/text')
const {manifest} = require('../core/manifest')

const here = path.join(__dirname, '..')
const json = name => JSON.parse(fs.readFileSync(path.join(here, name)))

test('the copy of the shared core is the one that Rox committed', () => {
  const found = Object.fromEntries(fs.readdirSync(path.join(here, 'core')).sort()
    .map(name => [name, hash(fs.readFileSync(path.join(here, 'core', name)))]))
  // Change the core in Rox, then run tools/editor_core.py.
  assert.deepEqual(found, json('core.json').files)
})

test('package.json is made from manifest.json and the core', () => {
  assert.deepEqual(json('package.json'), JSON.parse(JSON.stringify(manifest(json('manifest.json')))))
})
