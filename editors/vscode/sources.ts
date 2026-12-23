import fs from 'node:fs/promises'
import path from 'node:path'
import {hash} from './core/text.ts'
import type {Files, Snapshot} from './core/types.ts'
import type {Outline} from './report.ts'

export const PLAN = 'vox.project.json'

/** The module and its libraries, each with an optional signature and proof. */
export function capture({file, outline}: {file: string, outline: Pick<Outline, 'using'>}): Files {
  const names = [path.basename(file), ...(outline.using || [])]
  if (!names.every(name => /^[A-Za-z][A-Za-z0-9_]*\.ml$/.test(name))) {
    throw Error('Choose a file with a simple OxCaml module name.')
  }
  return {directory: path.dirname(file), file: names[0], names,
    optional: [PLAN, ...names.flatMap(name => ['.mli', '.antt'].map(suffix => name.slice(0, -3) + suffix))]}
}

/** The outline chose the libraries. It must be about these exact files. */
export function agrees(snapshot: Pick<Snapshot, 'file' | 'files'>, outline: Pick<Outline, 'source' | 'manifest'>) {
  const plan: Buffer | undefined = snapshot.files[PLAN]
  return hash(snapshot.files[snapshot.file]) === outline.source && (plan && hash(plan)) === outline.manifest
}

/** The project file selects sources. A proof is about the sources themselves. */
export function proved<S extends Pick<Snapshot, 'files'>>(snapshot: S): S {
  const {[PLAN]: _, ...files} = snapshot.files
  return {...snapshot, files}
}

/** Vox reads a private copy, so nothing is saved to the user's project. */
export async function stage<T>(cwd: string, snapshot: Pick<Snapshot, 'file' | 'files'>, action: (file: string) => Promise<T>) {
  const root = await fs.mkdtemp(path.join(cwd, 'source-'))
  try {
    for (const [file, data] of Object.entries(snapshot.files)) {
      await fs.writeFile(path.join(root, file), data, {flag: 'wx', mode: 0o600})
    }
    return await action(path.join(root, snapshot.file))
  } finally {
    await fs.rm(root, {recursive: true, force: true})
  }
}
