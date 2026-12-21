'use strict'

const fs = require('node:fs/promises')
const path = require('node:path')
const {createHash} = require('node:crypto')
const {spawn} = require('node:child_process')

const image = 'vox-antt-linux-amd64.tar.gz'
const host = process.platform + '-' + process.arch
const python = 'bin/python3.13'
const sha = data => createHash('sha256').update(data).digest('hex')
const pending = new Map()

async function checked(file, expected) {
  const data = await fs.readFile(file)
  if (sha(data) !== expected) throw Error('Vox integrity check failed for ' + file + '. Reinstall the VSIX.')
  return data
}

function extract(data, target) {
  return new Promise((resolve, reject) => {
    // Pipe the exact checked bytes to the platform tar. Nothing is
    // read from the workspace or selected using its search path.
    const tar = spawn('/usr/bin/tar', ['xzf', '-', '-C', target], {
      env: {PATH: '/usr/bin:/bin'}, stdio: ['pipe', 'ignore', 'pipe']
    })
    let reason = ''
    tar.stderr.on('data', chunk => { reason += chunk })
    tar.once('error', reject)
    tar.stdin.on('error', error => { if (error.code !== 'EPIPE') reject(error) })
    tar.once('close', code => code === 0 ? resolve() : reject(Error('Cannot unpack Vox. ' + reason)))
    tar.stdin.end(data)
  })
}

async function install(folder, archive, pin) {
  await fs.mkdir(path.dirname(folder), {recursive: true, mode: 0o700})
  try {
    await fs.access(folder)
  } catch (error) {
    if (error.code !== 'ENOENT') throw error
    const data = await checked(archive, pin.sha256)
    const stage = await fs.mkdtemp(folder + '.')
    try {
      await extract(data, stage)
      try {
        await fs.rename(stage, folder)
      } catch (error) {
        // A second VS Code window may finish first.
        if (error.code !== 'EEXIST' && error.code !== 'ENOTEMPTY') throw error
      }
    } finally {
      await fs.rm(stage, {recursive: true, force: true})
    }
  }
  await Promise.all(Object.entries(pin.members).map(([name, digest]) =>
    checked(path.join(folder, name), digest)))
  return path.join(folder, python)
}

async function configure(options, env, bundle = require('./package.json').voxBundle) {
  if (!bundle) {
    if (options.checker === 'bundled') throw Error('Install the release VSIX to use the bundled checker.')
    return options.python || 'python3'
  }
  if (options.checker === 'bundled') {
    for (const key of Object.keys(env)) {
      if (key.startsWith('ANTT') || key === 'RATTLE') delete env[key]
    }
  }
  const dir = path.join(path.dirname(options.bundle), '..', 'runtime')
  const custom = ['ANTT', 'ANTT_CORE', 'ANTT_BIN', 'ANTT_CONTAINER', 'ANTT_SSH'].some(key => env[key])
  if (custom) delete env.VOX_ANTT_IMAGE
  else env.VOX_ANTT_IMAGE = path.join(dir, image)
  if (options.python) return options.python
  const name = host + '.tar.gz'
  const pin = bundle[name]
  if (!pin) throw Error('No Vox runtime for ' + host + '. Set Vox: Python to a local interpreter.')
  const folder = path.join(options.storage || options.cwd, 'runtimes', pin.sha256)
  if (!pending.has(folder)) {
    pending.set(folder, install(folder, path.join(dir, name), pin).finally(() => pending.delete(folder)))
  }
  return pending.get(folder)
}

module.exports = {configure, install}
