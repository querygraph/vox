import path from 'node:path'
import readline from 'node:readline'
import {cancel} from './core/process.ts'
import type {Options} from './core/types.ts'
import {unit} from './protocol.ts'
import type {FileCheck} from './report.ts'
import * as runner from './runner.ts'

const steps = {
  inputs: 'Checking source and tool identities',
  compile: 'Compiling OxCaml and generating AnTT',
  kernels: 'Running AnTT with both kernels',
  reuse: 'Reusing both kernel results for identical AnTT inputs',
  audit: 'Checking the proof record against the source'
}
type Step = keyof typeof steps
const isStep = (name: unknown): name is Step => typeof name === 'string' && Object.hasOwn(steps, name)

export type Progress = (message: string, step: Step) => void
export type Settings = Pick<Options, 'cwd' | 'executable'> & {jobs?: unknown}

interface Request {
  finish(error: unknown): void
  finish(error: undefined, report: FileCheck): void
  signal: AbortSignal
  progress?: Progress
}
interface Worker {child: ReturnType<typeof runner.launch>, key: string, errors: string, pending?: Request}

// One request at a time. A cancelled check retires its entire worker so
// a late line can never be interpreted as the answer to the next request.
export class Proofs {
  worker: Worker | undefined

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

  start(tool: runner.Tool, settings: Settings, key: string) {
    const child = runner.launch(tool, settings, ['editor', '--progress'])
    const worker: Worker = {child, key, errors: ''}
    this.worker = worker
    const fail = (error: unknown) => {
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
        const name: unknown = report.phase
        if (!isStep(name) || Object.keys(report).length !== 1) {
          return fail(Error('Unexpected progress report from Vox.'))
        }
        try { request.progress?.(steps[name], name) } catch (error) { fail(error) }
        return
      }
      worker.pending = undefined
      if (report?.proof === true) request.finish(undefined, report)
      else request.finish(runner.failure(report, worker.errors))
      worker.errors = ''
    })
    return worker
  }

  // Another executable can be older than this worker, so use its commands.
  async direct(tool: runner.Tool, settings: Settings, file: string, name: string, signal: AbortSignal): Promise<FileCheck> {
    const run = (...review: string[]) => runner.run<FileCheck>(tool, settings,
      ['check', file, '--only', name, '-j', String(settings.jobs), ...review], undefined, signal)
    const report = await run()
    const files: FileCheck['files'] | undefined = report.files
    const fn = files?.at(-1)?.functions.find(f => f.name === name)
    // A review of a private function is an error. The second call reuses the proof.
    if (!fn?.public || !fn.promise) return report
    const {reviews} = await run('--review', unit(path.basename(file)) + '.' + name)
    return {...report, reviews}
  }

  async check(tool: runner.Tool, settings: Settings, file: string, name: string, signal: AbortSignal, progress?: Progress): Promise<FileCheck> {
    signal.throwIfAborted()
    if (settings.executable) {
      this.dispose()
      return this.direct(tool, settings, file, name, signal)
    }
    // Never reuse a process across a tool or transport change.
    const key = JSON.stringify([tool.command, tool.args, tool.env, settings.cwd])
    let worker = this.worker
    if (!worker || worker.key !== key || worker.pending) {
      this.dispose()
      worker = this.start(tool, settings, key)
    }
    const active = worker, data = {file, only: name, jobs: settings.jobs}
    return new Promise((resolve, reject) => {
      const stop = () => { if (this.worker === active) this.dispose() }
      const finish = (error: unknown, result?: FileCheck) => {
        signal.removeEventListener('abort', stop)
        if (result) resolve(result)
        else reject(error)
      }
      active.pending = {finish, signal, progress}
      signal.addEventListener('abort', stop, {once: true})
      active.child.stdin.write(JSON.stringify(data) + '\n')
    })
  }
}
