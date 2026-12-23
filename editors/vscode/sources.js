'use strict'

const fs = require('node:fs/promises')
const path = require('node:path')
const {hash} = require('./core/text')

const PLAN = 'vox.project.json'

// The module and its libraries, each with an optional signature and proof.
function capture({file, outline}) {
  const names = [path.basename(file), ...(outline.using || [])]
  if (!names.every(name => /^[A-Za-z][A-Za-z0-9_]*\.ml$/.test(name))) {
    throw Error('Choose a file with a simple OxCaml module name.')
  }
  return {directory: path.dirname(file), file: names[0], names,
    optional: [PLAN, ...names.flatMap(name => ['.mli', '.antt'].map(suffix => name.slice(0, -3) + suffix))]}
}

// The outline chose the libraries. It must be about these exact files.
function agrees(snapshot, outline) {
  const plan = snapshot.files[PLAN]
  return hash(snapshot.files[snapshot.file]) === outline.source && (plan && hash(plan)) === outline.manifest
}

// The project file selects sources. A proof is about the sources themselves.
function proved(snapshot) {
  const {[PLAN]: _, ...files} = snapshot.files
  return {...snapshot, files}
}

// Vox reads a private copy, so nothing is saved to the user's project.
async function stage(cwd, snapshot, action) {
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

module.exports = {PLAN, capture, agrees, proved, stage}
