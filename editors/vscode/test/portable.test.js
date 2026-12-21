'use strict'

const {test} = require('node:test')
const assert = require('node:assert/strict')
const fs = require('node:fs/promises')
const path = require('node:path')
const os = require('node:os')
const {createHash} = require('node:crypto')
const {execFile} = require('node:child_process')
const {promisify} = require('node:util')
const portable = require('../portable')

const digest = data => createHash('sha256').update(data).digest('hex')

test('verify runtime bytes before use and tolerate two windows installing together', async t => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'Vox runtime '))
  t.after(() => fs.rm(root, {recursive: true, force: true}))
  const source = path.join(root, 'bin')
  await fs.mkdir(source)
  await fs.writeFile(path.join(source, 'python3.13'), 'test')
  const payload = path.join(root, 'example.tar.gz')
  await promisify(execFile)('/usr/bin/tar', ['czf', payload, '-C', root, 'bin'])
  const target = path.join(root, 'private')
  const pin = {sha256: 'missing', members: {'bin/python3.13': digest('test')}}
  const install = () => portable.install(target, payload, pin)
  await assert.rejects(install(), /integrity/)
  await assert.rejects(fs.access(target))
  pin.sha256 = digest(await fs.readFile(payload))
  const [first, second] = await Promise.all([install(), install()])
  assert.equal(first, second)
  await fs.writeFile(first, 'changed')
  await assert.rejects(install(), /integrity/)
})

test('prefer explicit checker tools and allow a Python override', async () => {
  const settings = {bundle: '/home/user/vox/bin/vox', python: '/bin/python'}
  const local = {}
  assert.equal(await portable.configure(settings, local, {}), settings.python)
  assert.equal(local.VOX_ANTT_IMAGE, '/home/user/vox/runtime/vox-antt-linux-amd64.tar.gz')
  for (const key of ['ANTT_CONTAINER', 'ANTT_BIN', 'ANTT_SSH', 'ANTT', 'ANTT_CORE']) {
    const env = {[key]: 'explicit', ...local}
    await portable.configure(settings, env, {})
    assert(!env.VOX_ANTT_IMAGE)
    assert.equal(env[key], 'explicit')
  }
  const forced = {ANTT_SSH: 'old-host', ANTT_DOCKER: '/some/docker', RATTLE: '/elsewhere'}
  await portable.configure({...settings, checker: 'bundled'}, forced, {})
  assert.deepEqual(forced, local)
  await assert.rejects(portable.configure({...settings, python: ''}, {}, {}), /No Vox runtime/)
})
