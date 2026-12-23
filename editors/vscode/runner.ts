// How to start Vox, and what its answers mean.
import {existsSync} from 'node:fs'
import fs from 'node:fs/promises'
import os from 'node:os'
import path from 'node:path'
import * as core from './core/process.ts'
import type {Options} from './core/types.ts'
import type {VoxError} from './report.ts'

export interface Tool {command: string, args: string[], env: NodeJS.ProcessEnv}
export interface Setup {OxCaml: {ok: boolean, detail: string}, AnTT: {ok: boolean, detail: string}}
type Settings = Pick<Options, 'cwd' | 'extension' | 'executable'> & {toolsFile?: unknown, checker?: unknown}
type Place = Pick<Options, 'cwd'>

const toolKeys = ['VOX_SWITCH', 'RATTLE', 'ANTT', 'ANTT_CORE', 'ANTT_BIN',
  'ANTT_CONTAINER', 'ANTT_SSH', 'ANTT_DOCKER']
const checkerKeys = ['ANTT', 'ANTT_CORE', 'ANTT_BIN', 'ANTT_CONTAINER', 'ANTT_SSH']

/** Only machine-scoped settings can select executable paths or an SSH host. */
export async function tools(options: Settings): Promise<Tool> {
  const filename = typeof options.toolsFile === 'string' && options.toolsFile || path.join(os.homedir(), '.config', 'vox', 'tools.json')
  if (!path.isAbsolute(filename)) throw Error('Choose an absolute path for vox.toolsFile.')
  let config: Record<string, unknown> = {}
  try {
    config = JSON.parse(await fs.readFile(filename, 'utf8'))
  } catch (error) {
    if (options.toolsFile || (error as VoxError).code !== 'ENOENT') throw error
  }
  const env = {...process.env}
  // Choosing a local container must never inherit an old SSH destination.
  if (config.ANTT_CONTAINER !== undefined || config.ANTT_SSH !== undefined) {
    delete env.ANTT_DOCKER
    delete env.ANTT_SSH
    delete env.ANTT_CONTAINER
  }
  for (const key of toolKeys) {
    const value = config[key]
    if (value === undefined) continue
    if (typeof value !== 'string') throw Error('Invalid ' + key + ' in ' + filename)
    env[key] = value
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
  delete env.OCAMLPARAM
  if (options.checker === 'bundled') for (const key of checkerKeys) delete env[key]
  const image = path.join(options.extension, 'tool', 'vox-antt-linux-amd64.tar.gz')
  if (!env.VOX_ANTT_IMAGE && !checkerKeys.some(key => env[key]) && existsSync(image)) env.VOX_ANTT_IMAGE = image
  const command = options.executable || path.join(options.extension, 'tool', 'bin', 'vox')
  if (!path.isAbsolute(command)) throw Error('Choose an absolute path for vox.executable.')
  return {command, args: [], env}
}

const command = (tool: Tool, options: Place, args: string[]): core.Tool => ({...tool, args: [...tool.args, ...args], cwd: options.cwd})
export const launch = (tool: Tool, options: Place, args: string[]) => core.launch(command(tool, options, args))

/** Why Vox gave no proof, from whatever it printed. */
export function failure(data: any, errors: string): VoxError {
  if (data?.OxCaml && data.AnTT) {
    const issues = Object.entries(data as Setup).filter(([, check]) => !check.ok)
    if (issues.length) return Error(issues.map(([name, check]) => name + ' · ' + check.detail).join('\n'))
  }
  if (data?.proof === false && data.diagnostics?.length) {
    return Object.assign(Error(data.diagnostics[0].message), {diagnostics: data.diagnostics})
  }
  const message = data?.error || data?.message || errors || 'Vox exited without a proof.'
  return Object.assign(Error(data?.code ? data.code + ' · ' + message : message), {code: data?.code})
}

/** Run Vox and read its JSON. The caller says what to expect, and checks what it relies on. */
export async function run<T>(tool: Tool, options: Place, args: string[], input: string | undefined, signal: AbortSignal): Promise<T> {
  const {status, out, err} = await core.run(command(tool, options, [...args, '--json']), input ?? '', signal)
  const errors = err.trim()
  let data
  try {
    data = JSON.parse(out)
  } catch {
    throw Error(errors.slice(-1600) || 'Expected JSON from a Vox build supporting function selection.')
  }
  if (status !== 0) throw failure(data, errors)
  return data
}

export function destination(tool: Pick<Tool, 'env'>) {
  return tool.env.ANTT_SSH || tool.env.ANTT_CONTAINER ||
    (tool.env.VOX_ANTT_IMAGE ? 'bundled Docker' : 'local')
}

export async function checkSetup(tool: Tool, options: Place, signal: AbortSignal) {
  const data = await run<Partial<Setup>>(tool, options, ['doctor', '--editor'], undefined, signal)
  for (const name of ['OxCaml', 'AnTT'] as const) {
    if (data?.[name]?.ok !== true || typeof data[name].detail !== 'string') {
      throw Error('Missing ' + name + ' setup result. Check the Vox version.')
    }
  }
  return data as Setup
}
