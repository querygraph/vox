import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import test from 'node:test'
import {manifest} from '../../core/manifest.ts'
import {read} from '../../core/test/verdicts-1.ts'
import {digests} from '../dev/core.ts'

const here = path.join(import.meta.dirname, '..')
const json = (name: string) => JSON.parse(fs.readFileSync(path.join(here, name), 'utf8'))

test('the copy of the shared core is the one that Rox committed', () => {
  // Change the core in grotto, then run dev/core.ts.
  assert.deepEqual(digests(path.join(here, '../core')), json('../core.json').files)
})

test('what vox verdicts prints has the shared format', () => {
  const expected = fs.readFileSync(path.join(here, '../../vox/command/test/verdicts.t'), 'utf8')
  const reports = expected.match(/^  \{"format".*?\}\]\}$/gms)!
  assert.ok(reports.length > 1)
  for (const report of reports) assert.ok(read(report).length > 0)
})

test('package.json is made from manifest.json and the core', () => {
  assert.deepEqual(json('package.json'), JSON.parse(JSON.stringify(manifest(json('manifest.json')))))
})
