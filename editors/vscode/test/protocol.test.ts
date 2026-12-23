import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import os from 'node:os'
import path from 'node:path'
import test from 'node:test'
import {hash} from '../../core/text.ts'
import * as api from '../protocol.ts'
import type {CheckedFunction, Evidence, FileCheck, Review, Scope} from '../report.ts'
import * as runner from '../runner.ts'

test('never upgrade a missing claim, changed source or different selection to green', () => {
  const source = Buffer.from('let f n = n')
  const snapshot = {file: 'a.ml', files: {'a.ml': source}}
  const fn: CheckedFunction = {name: 'f', span: [[1, 0], [1, 11]], claims: []}
  const scope: Scope = {request: 'f', roots: [{name: 'f'}], included: ['f'], outside: []}
  const proof: Evidence = {kernels: ['new', 'proved'], axioms: [], directory: '/tmp/proof',
    sources: {'source/a.ml': hash(source)}, selections: {A: scope}, claims: ['Code.safe_f']}
  const report: FileCheck = {format: 'vox-file-check-1', proof: true, evidence: proof,
    files: [{unit: 'A', role: 'client', file: 'a.ml', functions: [fn]}]}
  const verify = () => api.verified(report, snapshot, 'f')
  assert.equal(verify().confirmed, false)
  fn.claims = [{kind: 'safe', claim: 'Code.safe_f'}]
  assert.equal(verify().confirmed, true)
  assert.equal(verify().statement, 'Safety')
  assert.equal(verify().work, 'Fresh check')
  report.replaySource = 'a'.repeat(64)
  assert.match(verify().work, /Recompiled/)
  report.reused = true
  assert.throws(verify, /reuse/)
  report.replaySource = undefined
  assert.equal(verify().work, 'Reused proof')
  report.reused = false
  proof.axioms = ['assumed']
  assert.throws(verify, /both AnTT/)
  proof.axioms = []
  scope.request = 'g'
  assert.throws(verify, /both AnTT/)
  scope.request = 'f'
  snapshot.files['a.ml'] = Buffer.from('let f n = 1')
  assert.throws(verify, /snapshot/)
})

test('describe a rule only for the function and digest in question', () => {
  const source = Buffer.from('let f n = n')
  const review = (name: string, digest: string): Review => ({digest, contract: {function: name, promise: 'ensures ok', definitions: {}, types: {}}})
  const good = review('A.f', 'a'.repeat(64))
  const read = (reviews?: Review[]) => api.verified({format: 'vox-file-check-1', proof: true, reviews,
    evidence: {kernels: ['new', 'proved'], axioms: [], directory: '/tmp/proof', claims: ['Code.safe_f'],
      sources: {'source/a.ml': hash(source)},
      selections: {A: {request: 'f', roots: [{name: 'f'}], included: ['f'], outside: []}}},
    files: [{unit: 'A', role: 'client', file: 'a.ml', functions: [{name: 'f', span: [[1, 0], [1, 11]], claims: [{kind: 'safe', claim: 'Code.safe_f'}]}]}]},
  {file: 'a.ml', files: {'a.ml': source}}, 'f').review
  assert.equal(read(undefined), undefined)
  assert.equal(read([good]), good)
  const bare = {digest: good.digest} as Review
  for (const wrong of [[], [good, good], [review('A.g', good.digest)], [review('A.f', 'short')], [bare]]) {
    assert.throws(() => read(wrong), /another rule/)
  }
})

test('cancel an external process without leaving the child running', async () => {
  const tool = {command: process.execPath, args: ['-e', 'setInterval(() => {}, 1000)', '--'], env: process.env}
  const abort = new AbortController()
  const check = runner.run(tool, {cwd: os.tmpdir()}, [], undefined, abort.signal)
  setTimeout(() => abort.abort(), 40)
  await assert.rejects(check, {name: 'AbortError'})
})

test('local tools never inherit an old remote destination', async t => {
  const cwd = await fs.mkdtemp(path.join(os.tmpdir(), 'Vox config '))
  t.after(() => fs.rm(cwd, {recursive: true, force: true}))
  const toolsFile = path.join(cwd, 'tools.json')
  const previous = {...process.env}
  t.after(() => { process.env = previous })
  process.env.ANTT_SSH = 'another-host'
  process.env.ANTT_DOCKER = '/remote/docker'
  delete process.env.VOX_ANTT_IMAGE
  await fs.writeFile(toolsFile, JSON.stringify({ANTT_CONTAINER: 'local'}))
  const {env} = await runner.tools({cwd, toolsFile, extension: cwd})
  assert.equal(env.ANTT_CONTAINER, 'local')
  assert.equal(env.ANTT_DOCKER, undefined)
  assert.equal(env.ANTT_SSH, undefined)
  await fs.writeFile(toolsFile, JSON.stringify({ANTT_SSH: 'trusted', ANTT_DOCKER: '/tool'}))
  const remote = await runner.tools({cwd, toolsFile, extension: cwd})
  assert.equal(remote.env.ANTT_SSH, 'trusted')
  assert.equal(remote.env.ANTT_DOCKER, '/tool')
  assert.equal(remote.command, path.join(cwd, 'tool/bin/vox'))
  const image = path.join(cwd, 'tool/vox-antt-linux-amd64.tar.gz')
  await fs.mkdir(path.dirname(image))
  await fs.writeFile(image, '')
  assert.equal((await runner.tools({cwd, toolsFile, extension: cwd})).env.VOX_ANTT_IMAGE, undefined)
  const bundled = await runner.tools({cwd, toolsFile, extension: cwd, checker: 'bundled'})
  assert.equal(bundled.env.ANTT_SSH, undefined)
  assert.equal(bundled.env.VOX_ANTT_IMAGE, image)
  await assert.rejects(runner.tools({cwd, toolsFile, extension: cwd, executable: 'vox'}), /absolute path/)
})

test('report tool errors even when no source span is available', async () => {
  const script = 'console.log(JSON.stringify({proof:false,code:"V501",error:"missing checker"})); process.exitCode=2'
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const check = runner.run(tool, {cwd: os.tmpdir()}, [], undefined, new AbortController().signal)
  await assert.rejects(check, {code: 'V501', message: /missing checker/})
})
