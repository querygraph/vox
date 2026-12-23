'use strict'

const path = require('node:path')
const readline = require('node:readline')
const {cancel} = require('./core/process')
const {unit} = require('./protocol')
const runner = require('./runner')

const steps = {
  inputs: 'Checking source and tool identities',
  compile: 'Compiling OxCaml and generating AnTT',
  kernels: 'Running AnTT with both kernels',
  reuse: 'Reusing both kernel results for identical AnTT inputs',
  audit: 'Checking the proof record against the source'
}

// One request at a time. A cancelled check retires its entire worker so
// a late line can never be interpreted as the answer to the next request.
class Proofs {
  dispose() {
    const old = this.worker
    if (!old) return
    this.worker = undefined
    const pending = old.pending
    old.pending = undefined
    if (pending) {
      pending.finish(pending.signal.reason || Error('Vox check interrupted'))
      cancel(old.child)
    } else {
      old.child.stdin.end()
    }
  }

  start(tool, settings, key) {
    const child = runner.launch(tool, settings, ['editor', '--progress'])
    const worker = {child, key, errors: ''}
    this.worker = worker
    const fail = error => {
      if (this.worker !== worker) return
      this.worker = undefined
      cancel(child)
      worker.pending?.finish(error)
    }
    child.stderr.on('data', data => { worker.errors = (worker.errors + data.toString()).slice(-1600) })
    child.stdin.on('error', fail)
    child.on('error', fail)
    child.on('close', () => fail(Error(worker.errors.trim() || 'Vox stopped before finishing.')))
    const output = readline.createInterface({input: child.stdout, crlfDelay: Infinity})
    output.on('line', line => {
      if (this.worker !== worker) return
      if (!worker.pending) return fail(Error('Unexpected response from Vox.'))
      let report
      try {
        report = JSON.parse(line)
      } catch {
        return fail(Error('Invalid response from Vox.'))
      }
      const request = worker.pending
      if (report && Object.hasOwn(report, 'phase')) {
        const name = report.phase
        if (typeof name !== 'string' || !Object.hasOwn(steps, name) || Object.keys(report).length !== 1) {
          return fail(Error('Unexpected progress report from Vox.'))
        }
        try { request.progress?.(steps[name], name) } catch (error) { fail(error) }
        return
      }
      worker.pending = undefined
      request.finish(report?.proof === true ? undefined : runner.failure(report, worker.errors), report)
      worker.errors = ''
    })
  }

  // Another executable can be older than this worker, so use its commands.
  async direct(tool, settings, file, name, signal) {
    const run = (...review) => runner.run(tool, settings,
      ['check', file, '--only', name, '-j', String(settings.jobs), ...review], undefined, signal)
    const report = await run()
    const fn = report.files?.at(-1).functions.find(f => f.name === name)
    // A review of a private function is an error. The second call reuses the proof.
    if (!fn?.public || !fn.promise) return report
    const {reviews} = await run('--review', unit(path.basename(file)) + '.' + name)
    return {...report, reviews}
  }

  async check(tool, settings, file, name, signal, progress) {
    signal.throwIfAborted()
    if (settings.executable) {
      this.dispose()
      return this.direct(tool, settings, file, name, signal)
    }
    // Never reuse a process across a tool or transport change.
    const key = JSON.stringify([tool.command, tool.args, tool.env, settings.cwd])
    if (this.worker?.key !== key || this.worker.pending) {
      this.dispose()
      this.start(tool, settings, key)
    }
    const worker = this.worker
    const data = {file, only: name, jobs: settings.jobs}
    return new Promise((resolve, reject) => {
      const stop = () => { if (this.worker === worker) this.dispose() }
      const finish = (error, result) => {
        signal.removeEventListener('abort', stop)
        if (error) reject(error)
        else resolve(result)
      }
      worker.pending = {finish, signal, progress}
      signal.addEventListener('abort', stop, {once: true})
      worker.child.stdin.write(JSON.stringify(data) + '\n')
    })
  }
}

module.exports = {Proofs}
