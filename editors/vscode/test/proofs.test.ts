import assert from 'node:assert/strict'
import os from 'node:os'
import test from 'node:test'
import {Proofs} from '../proofs.ts'
import type {Settings} from '../proofs.ts'
import type {Tool} from '../runner.ts'

/** What the stand-ins for Vox answer. */
interface Answer {proof: true, pid: number, request: {file: string, only: string, jobs: number}, reviews?: string[]}

const check = (service: Proofs, tool: Tool, settings: Settings, file: string, name: string, abort = new AbortController(), progress?: (message: string, step: string) => void) =>
  service.check(tool, settings, file, name, abort.signal, progress) as Promise<unknown> as Promise<Answer>

const script = `
require('node:readline').createInterface({input: process.stdin}).on('line', line => {
  const request = JSON.parse(line)
  if (request.only === 'phase') console.log(JSON.stringify({phase:'compile'}))
  if (request.only === 'mixed') return console.log(JSON.stringify({phase:'audit', proof:true}))
  if (request.only === 'unknown') return console.log(JSON.stringify({phase:'unknown'}))
  if (request.only === 'waiting') return console.log(JSON.stringify({phase:'kernels'}))
  if (request.only === 'hang') return
  if (request.only === 'invalid') return console.log('invalid JSON')
  if (request.only === 'exit') return process.exit(1)
  if (request.only === 'bad') return console.log(JSON.stringify({proof:false, error:"rejected"}))
  console.log(JSON.stringify({proof:true, request, pid:process.pid}))
})`

test('reuse a reader for multiple snapshots and retire it on a transport change', async t => {
  const service = new Proofs()
  t.after(() => service.dispose())
  const tool: Tool = {command: process.execPath, args: ['-e', script, '--'], env: {...process.env}}
  const ask = (name: string) => check(service, tool, {cwd: os.tmpdir(), jobs: 3}, 'a file.ml', name)
  const first = await ask('limit')
  assert.deepEqual(first.request, {file: 'a file.ml', only: 'limit', jobs: 3})
  await assert.rejects(ask('bad'), /rejected/)
  assert.equal((await ask('other')).pid, first.pid)
  tool.env.ANTT_CONTAINER = 'new'
  const next = await ask('other')
  assert.notEqual(first.pid, next.pid)
  await assert.rejects(ask('invalid'), /Invalid response/)
  await assert.rejects(ask('exit'), /stopped/)
  assert((await ask('limit')).proof)
})

test('a cancelled request cannot answer a subsequent request', async t => {
  const service = new Proofs()
  t.after(() => service.dispose())
  const tool: Tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const ask = (name: string, abort?: AbortController) => check(service, tool, {cwd: os.tmpdir(), jobs: 1}, 'volume.ml', name, abort)
  const first = await ask('first')
  const abort = new AbortController()
  const pending = ask('hang', abort)
  abort.abort()
  await assert.rejects(pending, {name: 'AbortError'})
  const second = await ask('second')
  assert.notEqual(first.pid, second.pid)
  assert.equal(second.request.only, 'second')
})

test('progress never completes a check or rescues a cancelled one', async t => {
  const service = new Proofs()
  t.after(() => service.dispose())
  const tool: Tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const stages: [string, string][] = []
  const ask = (name: string, abort = new AbortController()) => check(service, tool,
    {cwd: os.tmpdir(), jobs: 1}, 'volume.ml', name, abort,
    (message, stage) => {
      stages.push([message, stage])
      if (name === 'waiting') abort.abort()
    })
  const first = await ask('phase')
  assert.equal(first.request.only, 'phase')
  assert.deepEqual(stages, [['Compiling OxCaml and generating AnTT', 'compile']])
  await assert.rejects(ask('waiting'), {name: 'AbortError'})
  assert.notEqual((await ask('limit')).pid, first.pid)
  await assert.rejects(ask('mixed'), /Unexpected progress/)
  await assert.rejects(ask('unknown'), /Unexpected progress/)
  assert.equal((await ask('limit')).request.only, 'limit')
})

test('another executable reviews a public rule in a second call', async () => {
  const script = `
    const args = process.argv.slice(1), private_ = args.includes('hidden')
    const f = {name: args[args.indexOf('--only') + 1], public: !private_, promise: 'ensures ok'}
    const at = args.indexOf('--review')
    if (at > 0 && private_) process.exit(9)
    console.log(JSON.stringify({proof: true, files: [{functions: [f]}], ...(at > 0 ? {reviews: [args[at + 1]]} : {})}))`
  const tool: Tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const ask = (name: string) => check(new Proofs(), tool, {cwd: os.tmpdir(), jobs: 1, executable: '/x/vox'}, '/x/volume.ml', name)
  assert.deepEqual((await ask('limit')).reviews, ['Volume.limit'])
  assert.equal((await ask('hidden')).reviews, undefined)
})
