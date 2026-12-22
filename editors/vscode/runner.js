'use strict'

const fs = require('node:fs/promises')
const path = require('node:path')
const os = require('node:os')
const {spawn} = require('node:child_process')
const portable = require('./portable')

const toolKeys = ['VOX_SWITCH', 'RATTLE', 'ANTT', 'ANTT_CORE', 'ANTT_BIN',
  'ANTT_CONTAINER', 'ANTT_SSH', 'ANTT_DOCKER']

// Only machine-scoped settings can select executable paths or an SSH host.
// Run the bundle under -I, even when VS Code keeps its workspace storage
// inside a different Vox checkout. An explicit executable sets its own policy.
async function tools(options) {
  const filename = options.toolsFile || path.join(os.homedir(), '.config', 'vox', 'tools.json')
  if (!path.isAbsolute(filename)) throw Error('Choose an absolute path for vox.toolsFile.')
  let config = {}
  try {
    config = JSON.parse(await fs.readFile(filename, 'utf8'))
  } catch (error) {
    if (options.toolsFile || error.code !== 'ENOENT') throw error
  }
  const env = {...process.env}
  // Choosing a local container must never inherit an old SSH destination.
  if (config.ANTT_CONTAINER !== undefined || config.ANTT_SSH !== undefined) {
    delete env.ANTT_DOCKER
    delete env.ANTT_SSH
    delete env.ANTT_CONTAINER
  }
  for (const key of toolKeys) {
    if (config[key] !== undefined) {
      if (typeof config[key] !== 'string') throw Error('Invalid ' + key + ' in ' + filename)
      env[key] = config[key]
    }
  }
  const bins = config.binDirectories || []
  if (!Array.isArray(bins) || !bins.every(p => typeof p === 'string' && path.isAbsolute(p))) {
    throw Error('binDirectories must contain absolute directories.')
  }
  const home = os.homedir()
  const defaults = [path.join(home, '.docker', 'bin'),
    path.join(home, '.local', 'bin'), '/opt/homebrew/bin', '/usr/local/bin', '/usr/bin', '/bin']
  const switchBin = path.join(home, '.opam', '5.4.0+ox', 'bin')
  const search = [...bins, switchBin, ...(env.PATH || '').split(path.delimiter), ...defaults]
  env.PATH = [...new Set(search.filter(p => path.isAbsolute(p)))].join(path.delimiter)
  env.VOX_OUT = path.join(options.cwd, 'driver')
  delete env.VOX_AUROX
  delete env.PYTHONPATH
  delete env.OCAMLPARAM
  const bundled = !options.executable
  const command = bundled ? await portable.configure(options, env) : options.executable
  if (!bundled && !path.isAbsolute(command)) throw Error('Choose an absolute path for vox.executable.')
  const args = bundled ? ['-I', '-B', '-S', options.bundle] : []
  return {command, args, env}
}

function cancel(child) {
  if (child.exitCode !== null || !child.pid) return
  try {
    if (process.platform === 'win32') child.kill()
    else process.kill(-child.pid, 'SIGTERM')
  } catch (error) {
    if (error.code !== 'ESRCH') throw error
  }
}

function launch(tool, options, args) {
  return spawn(tool.command, [...tool.args, ...args], {
    cwd: options.cwd, env: tool.env, shell: false,
    detached: process.platform !== 'win32', stdio: ['pipe', 'pipe', 'pipe']
  })
}

function failure(data, errors) {
  if (data?.OxCaml && data.AnTT) {
    const issues = Object.entries(data).filter(([, check]) => !check.ok)
    if (issues.length) return Error(issues.map(([name, check]) => name + ' · ' + check.detail).join('\n'))
  }
  if (data?.proof === false && data.diagnostics?.length) {
    return Object.assign(Error(data.diagnostics[0].message), {diagnostics: data.diagnostics})
  }
  const message = data?.error || data?.message || errors || 'Vox exited without a proof.'
  return Object.assign(Error(data?.code ? data.code + ' · ' + message : message), {code: data?.code})
}

async function run(tool, options, args, input, signal) {
  signal.throwIfAborted()
  return new Promise((resolve, reject) => {
    const child = launch(tool, options, [...args, '--json'])
    const stop = () => cancel(child)
    signal.addEventListener('abort', stop, {once: true})
    const out = [], err = []
    let processError
    child.stdout.on('data', data => out.push(data))
    child.stderr.on('data', data => err.push(data))
    child.on('error', error => { processError = error })
    child.stdin.on('error', error => { if (error.code !== 'EPIPE') processError = error })
    child.once('close', status => {
      signal.removeEventListener('abort', stop)
      if (signal.aborted) return reject(signal.reason)
      if (processError) return reject(processError)
      const errors = Buffer.concat(err).toString().trim()
      try {
        const data = JSON.parse(Buffer.concat(out).toString())
        if (status === 0) return resolve(data)
        reject(failure(data, errors))
      } catch {
        reject(Error(errors.slice(-1600) || 'Expected JSON from a Vox build supporting function selection.'))
      }
    })
    child.stdin.end(input)
  })
}

function destination(tool) {
  return tool.env.ANTT_SSH || tool.env.ANTT_CONTAINER ||
    (tool.env.VOX_ANTT_IMAGE ? 'bundled Docker' : 'local')
}

async function checkSetup(tool, options, signal) {
  const data = await run(tool, options, ['doctor', '--editor'], undefined, signal)
  for (const name of ['OxCaml', 'AnTT']) {
    if (data?.[name]?.ok !== true || typeof data[name].detail !== 'string') {
      throw Error('Missing ' + name + ' setup result. Check the Vox version.')
    }
  }
  return data
}

module.exports = {tools, run, launch, cancel, failure, destination, checkSetup}
