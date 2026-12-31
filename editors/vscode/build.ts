// Test the editor and make a VSIX in _build/, for this machine. `--manifest` only writes package.json again.
// VOX_ANTT_IMAGE names the released checker to put inside. Without it, the VSIX uses this developer's own.
import {execFileSync} from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import {build, writeManifest} from '../core/dev/build.ts'
import {hash} from '../core/text.ts'

const here = import.meta.dirname, root = path.join(here, '../..')
const IMAGE = 'vox-antt-linux-amd64.tar.gz'

function image(): Record<string, string> {
  const place = process.env.VOX_ANTT_IMAGE
  if (!place) return {}
  const pin = JSON.parse(fs.readFileSync(path.join(root, 'vox/kernels/portable.json'), 'utf8')).files[IMAGE]
  if (hash(fs.readFileSync(place)) !== pin.sha256) throw Error('This is not the released AnTT checker: ' + place)
  return {['tool/' + IMAGE]: place}
}

if (process.argv.includes('--manifest')) {
  writeManifest(here)
} else {
  execFileSync('opam', ['exec', '--switch=5.4.0+ox', '--', 'dune', 'build', '--root', '.', '--profile', 'release', 'vox/command/vox.exe', 'vox/dev/dev.exe'], {cwd: root, stdio: 'inherit'})
  const program = path.join(root, '_build/program/vox')
  execFileSync('opam', ['exec', '--switch=5.4.0+ox', '--', '_build/default/vox/dev/dev.exe', 'program', '_build/default/vox/command/vox.exe', program], {cwd: root, stdio: 'inherit'})
  const inside = (folder: string, from: string, names: string[]) => Object.fromEntries(names.map(name => [folder + '/' + name, path.join(from, name)]))
  const examples = inside('example', path.join(here, 'example'), ['volume.ml', 'privacy.ml', 'policy.ml', 'typesec.tar.gz'])
  const notices = {'LICENSE.txt': path.join(root, 'LICENSE'), 'NOTICE.txt': path.join(root, 'NOTICE'), 'THIRD-PARTY.txt': path.join(root, 'THIRD-PARTY.txt')}
  const library = path.join(root, 'aurox')
  const aurox = inside('example/aurox', library, fs.readdirSync(library).filter(name => /^dune|\.mli?$/.test(name)))
  console.log(build({
    folder: here, types: path.join(here, '..'),
    files: {...notices, 'tool/bin/vox': program, ...examples, ...aurox, ...image()},
    programs: ['tool/bin/vox'], platform: `${process.platform}-${process.arch}`, out: path.join(root, '_build/vscode'),
  }))
}
