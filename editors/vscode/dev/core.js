'use strict'

// Copy the editor core that Vox shares with Rox, and record what was copied. The core lives in
// the Rox repository, so change it there. The tests compare the copy with core.json.
//   node editors/vscode/dev/core.js ROX_CHECKOUT
const {execFileSync} = require('node:child_process')
const fs = require('node:fs')
const path = require('node:path')
const {hash} = require('../core/text')

const here = path.join(__dirname, '..')

/** The digest of each file in a copy of the core. */
const digests = folder => Object.fromEntries(fs.readdirSync(folder, {recursive: true, withFileTypes: true})
  .filter(entry => entry.isFile()).map(entry => path.join(entry.parentPath, entry.name)).sort()
  .map(place => [path.relative(folder, place), hash(fs.readFileSync(place))]))

function copy(rox) {
  const source = path.join(rox, 'editors/core'), target = path.join(here, 'core')
  const git = (...args) => execFileSync('git', ['-C', source, ...args], {encoding: 'utf8'}).trim()
  if (git('status', '--porcelain', '--', '.')) throw Error('Commit the core in Rox first.')
  const names = git('ls-files', '.').split('\n')
  fs.rmSync(target, {recursive: true, force: true})
  for (const name of names) {
    fs.mkdirSync(path.dirname(path.join(target, name)), {recursive: true})
    fs.copyFileSync(path.join(source, name), path.join(target, name))
  }
  const revision = git('log', '-1', '--format=%H', '--', '.')
  fs.writeFileSync(path.join(here, 'core.json'), JSON.stringify({revision, files: digests(target)}, null, 2) + '\n')
  return `Copied ${names.length} files from ${revision}`
}

if (require.main === module) console.log(copy(process.argv[2]))
module.exports = {digests}
