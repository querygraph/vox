import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import test from 'node:test'
import {manifest} from '../../core/manifest.ts'
import {digests} from '../dev/core.ts'

const here = path.join(import.meta.dirname, '..')
const json = (name: string) => JSON.parse(fs.readFileSync(path.join(here, name), 'utf8'))

test('the copy of the shared core is the one that Rox committed', () => {
  // Change the core in grotto, then run dev/core.ts.
  assert.deepEqual(digests(path.join(here, '../core')), json('../core.json').files)
})

test('package.json is made from manifest.json and the core', () => {
  assert.deepEqual(json('package.json'), JSON.parse(JSON.stringify(manifest(json('manifest.json')))))
})
