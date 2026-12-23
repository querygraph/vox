// Try the built VSIX in a real VS Code, as somebody would who has only Docker and the OxCaml switch. Any
// other tool of this developer ends the test. VOX_TEST_EXTERNAL=1 uses the developer's own checker instead,
// and VOX_TEST_TYPESEC=1 also runs the TypeSec lesson.
//   node editors/vscode/test/try.ts vox
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import {main, packaged} from '../../core/dev/try.ts'

const FORBIDDEN = ['python3', 'python', 'git', 'cargo', 'lean', 'leanchecker', 'ssh', 'antt', 'antt-core', 'dune', 'ocamlfind']
const here = import.meta.dirname
const {version} = JSON.parse(fs.readFileSync(path.join(here, '../package.json'), 'utf8'))
const vsix = path.join(here, `../../../_build/vscode/vox-${version}-${process.platform}-${process.arch}.vsix`)

// The TypeSec programs need Dune and Findlib.
const allowed = process.env.VOX_TEST_TYPESEC ? ['dune', 'ocamlfind'] : []

function isolate(folder: string) {
  const bin = path.join(folder, 'forbidden')
  fs.mkdirSync(bin)
  for (const name of FORBIDDEN.filter(name => !allowed.includes(name))) {
    fs.writeFileSync(path.join(bin, name), '#!/bin/sh\necho "$0" >> "${0%/*}/../used"\nexit 98\n', {mode: 0o700})
  }
  for (const key of Object.keys(process.env)) if (/^(ANTT|VOX_|RATTLE)/.test(key) && key !== 'VOX_TEST_TYPESEC') delete process.env[key]
  // The tests choose this file in the settings of their own profile.
  process.env.VOX_TEST_TOOLS = path.join(folder, 'tools.json')
  fs.writeFileSync(process.env.VOX_TEST_TOOLS, JSON.stringify({binDirectories: [bin], RATTLE: path.join(folder, 'missing')}))
}

const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'Vox tools '))
try {
  if (!process.env.VOX_TEST_EXTERNAL) isolate(folder)
  await main({vox: packaged(vsix, here)})
  const used = path.join(folder, 'used')
  if (fs.existsSync(used)) {
    console.log('Vox used a forbidden tool:\n' + fs.readFileSync(used, 'utf8'))
    process.exitCode = 1
  }
} finally {
  fs.rmSync(folder, {recursive: true, force: true})
}
