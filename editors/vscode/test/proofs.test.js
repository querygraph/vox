'use strict'

const {test} = require('node:test')
const assert = require('node:assert/strict')
const os = require('node:os')
const {Proofs} = require('../proofs')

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
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: {...process.env}}
  const check = name => service.check(tool, {cwd: os.tmpdir(), jobs: 3},
    'a file.ml', name, new AbortController().signal)
  const first = await check('limit')
  assert.deepEqual(first.request, {file: 'a file.ml', only: 'limit', jobs: 3})
  await assert.rejects(check('bad'), /rejected/)
  assert.equal((await check('other')).pid, first.pid)
  tool.env.ANTT_CONTAINER = 'new'
  const next = await check('other')
  assert.notEqual(first.pid, next.pid)
  await assert.rejects(check('invalid'), /Invalid response/)
  await assert.rejects(check('exit'), /stopped/)
  assert((await check('limit')).proof)
})

test('a cancelled request cannot answer a subsequent request', async t => {
  const service = new Proofs()
  t.after(() => service.dispose())
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const check = (name, abort = new AbortController()) => service.check(tool,
    {cwd: os.tmpdir(), jobs: 1}, 'volume.ml', name, abort.signal)
  const first = await check('first')
  const abort = new AbortController()
  const pending = check('hang', abort)
  abort.abort()
  await assert.rejects(pending, {name: 'AbortError'})
  const second = await check('second')
  assert.notEqual(first.pid, second.pid)
  assert.equal(second.request.only, 'second')
})

test('progress never completes a check or rescues a cancelled one', async t => {
  const service = new Proofs()
  t.after(() => service.dispose())
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const stages = []
  const check = (name, abort = new AbortController()) => service.check(tool,
    {cwd: os.tmpdir(), jobs: 1}, 'volume.ml', name, abort.signal,
    (message, stage) => {
      stages.push([message, stage])
      if (name === 'waiting') abort.abort()
    })
  const first = await check('phase')
  assert.equal(first.request.only, 'phase')
  assert.deepEqual(stages, [['Compiling OxCaml and generating AnTT', 'compile']])
  await assert.rejects(check('waiting'), {name: 'AbortError'})
  assert.notEqual((await check('limit')).pid, first.pid)
  await assert.rejects(check('mixed'), /Unexpected progress/)
  await assert.rejects(check('unknown'), /Unexpected progress/)
  assert.equal((await check('limit')).request.only, 'limit')
})

test('another executable reviews a public rule in a second call', async () => {
  const script = `
    const args = process.argv.slice(1), private_ = args.includes('hidden')
    const f = {name: args[args.indexOf('--only') + 1], public: !private_, promise: 'ensures ok'}
    const at = args.indexOf('--review')
    if (at > 0 && private_) process.exit(9)
    console.log(JSON.stringify({proof: true, files: [{functions: [f]}], ...(at > 0 ? {reviews: [args[at + 1]]} : {})}))`
  const tool = {command: process.execPath, args: ['-e', script, '--'], env: process.env}
  const check = name => new Proofs().check(tool, {cwd: os.tmpdir(), jobs: 1, executable: '/x/vox'}, '/x/volume.ml', name,
    new AbortController().signal)
  assert.deepEqual((await check('limit')).reviews, ['Volume.limit'])
  assert.equal((await check('hidden')).reviews, undefined)
})
