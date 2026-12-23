'use strict'

// Test the editor and make a VSIX in _build/, for this machine. `--manifest` only writes package.json again.
// VOX_ANTT_IMAGE names the released checker to put inside. Without it, the VSIX uses this developer's own.
const {execFileSync} = require('node:child_process')
const fs = require('node:fs')
const path = require('node:path')
const {build, writeManifest} = require('./core/dev/build')
const {hash} = require('./core/text')

const root = path.join(__dirname, '../..')
const IMAGE = 'vox-antt-linux-amd64.tar.gz'

function image() {
  const place = process.env.VOX_ANTT_IMAGE
  if (!place) return {}
  const pin = JSON.parse(fs.readFileSync(path.join(root, 'vox/kernels/portable.json'))).files[IMAGE]
  if (hash(fs.readFileSync(place)) !== pin.sha256) throw Error('This is not the released AnTT checker: ' + place)
  return {['tool/' + IMAGE]: place}
}

if (process.argv.includes('--manifest')) {
  writeManifest(__dirname)
} else {
  execFileSync('opam', ['exec', '--switch=5.4.0+ox', '--', 'dune', 'build', '--root', '.', '--profile', 'release', 'vox/command/vox.exe'], {cwd: root, stdio: 'inherit'})
  const inside = (folder, from, names) => Object.fromEntries(names.map(name => [folder + '/' + name, path.join(from, name)]))
  const examples = inside('example', path.join(__dirname, 'example'), ['volume.ml', 'privacy.ml', 'policy.ml', 'typesec.tar.gz'])
  const library = path.join(root, 'aurox')
  const aurox = inside('example/aurox', library, fs.readdirSync(library).filter(name => /^dune|\.mli?$/.test(name)))
  console.log(build({
    folder: __dirname,
    files: {'LICENSE.txt': path.join(root, 'LICENSE'), 'tool/bin/vox': path.join(root, '_build/default/vox/command/vox.exe'), ...examples, ...aurox, ...image()},
    programs: ['tool/bin/vox'], platform: `${process.platform}-${process.arch}`, out: path.join(root, '_build/vscode'),
  }))
}
