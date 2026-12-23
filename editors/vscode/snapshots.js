'use strict'

const fs = require('node:fs/promises')
const path = require('node:path')
const {hash} = require('./protocol')

// A single proof covers one immutable snapshot of the visible buffer
// and its companions. Nothing is saved to the user's project.
async function capture(source, outline, buffer) {
  const directory = path.dirname(source), file = path.basename(source)
  const libraries = outline.using || []
  const files = {}, watched = new Set()
  let dirty = false
  async function read(name, required) {
    const filename = path.join(directory, name)
    watched.add(filename)
    const open = buffer(filename)
    if (open?.dirty) {
      dirty = true
      return Buffer.from(open.text)
    }
    try {
      const stat = await fs.lstat(filename)
      if (!stat.isFile()) throw Error('Expected a regular file for ' + name)
      const data = await fs.readFile(filename)
      if (open && !data.equals(Buffer.from(open.text))) {
        throw Error(name + ' differs from the saved UTF-8 file. Reload it before checking.')
      }
      return data
    } catch (error) {
      if (!required && error.code === 'ENOENT') return undefined
      throw error
    }
  }
  const plan = await read('vox.project.json', false)
  if ((plan && hash(plan)) !== outline.manifest) {
    throw Error('The project manifest changed. Save it and retry the check.')
  }
  for (const unit of [file, ...libraries]) {
    if (!/^[A-Za-z][A-Za-z0-9_]*\.ml$/.test(unit)) throw Error('Choose a file with a simple OxCaml module name.')
    for (const suffix of ['.ml', '.mli', '.antt']) {
      const name = unit.slice(0, -3) + suffix
      const content = await read(name, suffix === '.ml')
      if (content !== undefined) files[name] = content
    }
  }
  if (hash(files[file]) !== outline.source) throw Error('The editor content changed. Please retry.')
  return {directory, file, plan, files, watched, dirty}
}

function same(a, b) {
  return a.file === b.file && (a.plan ? !!b.plan?.equals(a.plan) : !b.plan) &&
    Object.keys(a.files).length === Object.keys(b.files).length &&
    Object.keys(a.files).every(file => b.files[file]?.equals(a.files[file]))
}

async function withSources(cwd, snapshot, action) {
  const root = await fs.mkdtemp(path.join(cwd, 'source-'))
  try {
    for (const [file, data] of Object.entries(snapshot.files)) {
      await fs.writeFile(path.join(root, file), data, {flag: 'wx', mode: 0o600})
    }
    // The project file tells Vox which library each module uses.
    if (snapshot.plan) await fs.writeFile(path.join(root, 'vox.project.json'), snapshot.plan, {flag: 'wx', mode: 0o600})
    return await action([path.join(root, snapshot.file)])
  } finally {
    await fs.rm(root, {recursive: true, force: true})
  }
}

module.exports = {capture, same, withSources}
