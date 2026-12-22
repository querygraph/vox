'use strict'

// These tests execute the packaged extension against the real compiler and
// checkers. They only edit files created by the isolated test profile.
const assert = require('node:assert/strict')
const path = require('node:path')
const fs = require('node:fs/promises')
const vscode = require('vscode')

const execute = (...args) => vscode.commands.executeCommand(...args)
const wait = ms => new Promise(resolve => setTimeout(resolve, ms))

async function until(action, message) {
  for (let i = 0; i < 100; i++) {
    const value = await action()
    if (value) return value
    await wait(100)
  }
  assert.fail(message)
}

async function exercisePolicy(ext) {
  await execute('vox.openTypeSecPolicy')
  // A proof can still have focus in the other group during the switch.
  const editor = await until(() => vscode.window.visibleTextEditors.find(e =>
    path.basename(e.document.fileName) === 'privacy.ml'), 'policy did not open')
  const doc = editor.document
  const pathOnDisk = doc.fileName
  const example = path.join(ext.extensionPath, 'example/privacy.ml')
  assert.equal(path.basename(pathOnDisk), 'privacy.ml')
  assert.notEqual(pathOnDisk, example)
  const saved = await fs.readFile(example, 'utf8')
  assert.equal(doc.getText(), saved)
  const check = async () => {
    const link = await until(async () => {
      const lenses = await execute('vscode.executeCodeLensProvider', doc.uri, 20)
      return lenses.find(l => l.command?.command === 'vox.verifyFunction' &&
        l.command.arguments[2] === 'search')?.command
    }, 'missing Verify search')
    return execute(link.command, ...link.arguments)
  }
  const correct = await check()
  assert.equal(correct?.verified, true, JSON.stringify(correct))
  assert.equal(correct.statement, 'Ensures correct')
  assert.deepEqual(correct.included, ['disclosure', 'correct', 'search'])
  const change = async (from, to) => {
    const start = doc.getText().indexOf('disclosure within ' + from)
    assert(start > 0)
    const at = start + 'disclosure within '.length
    const range = new vscode.Range(doc.positionAt(at), doc.positionAt(at + from.length))
    assert(await editor.edit(edit => edit.replace(range, to)))
  }
  await change('false', 'true')
  const wrong = await check()
  assert.equal(wrong?.verified, false, JSON.stringify(wrong))
  assert.equal(wrong.code, 'V302')
  assert.match(wrong.message, /search false/)
  assert.equal(await fs.readFile(pathOnDisk, 'utf8'), saved)
  await change('true', 'false')
  assert.equal((await check())?.verified, true)
  assert.equal(doc.getText(), saved)
  await doc.save()
  // Opening the lesson a second time must preserve the learner's file.
  const mine = saved + '(* My note *)\n'
  assert(await editor.edit(edit => edit.insert(doc.positionAt(saved.length), '(* My note *)\n')))
  assert(await doc.save())
  await execute('vox.openTypeSecPolicy')
  assert.equal(await fs.readFile(pathOnDisk, 'utf8'), mine)
  assert.equal(await fs.readFile(example, 'utf8'), saved)
  console.log('TypeSec policy verified, rejected and repaired. Learner edits survived reopening.')
}

async function run() {
  const ext = vscode.extensions.getExtension('querygraph.vox')
  assert(ext && vscode.workspace.isTrusted)
  await ext.activate()
  const setup = await execute('vox.checkSetup')
  assert.equal(setup?.OxCaml.ok, true)
  assert.equal(setup?.AnTT.ok, true)
  assert.match(setup.AnTT.detail, /both kernels/)
  console.log('Checked the native compiler and both kernels before opening a file')
  await execute('vox.openExample')
  const editor = vscode.window.activeTextEditor
  const doc = editor.document
  const file = doc.uri.fsPath
  const saved = await fs.readFile(file, 'utf8')
  assert.equal(path.basename(file), 'volume.ml')
  assert.notEqual(path.join(ext.extensionPath, 'example/volume.ml'), file)
  assert.equal(doc.getText(), saved)
  const problems = () => vscode.languages.getDiagnostics(doc.uri).filter(d => d.source === 'Vox')
  const lenses = async () => (await execute('vscode.executeCodeLensProvider', doc.uri, 20))
    .filter(l => l.command?.command === 'vox.verifyFunction')
  const limit = async () => (await lenses()).find(l => l.command.arguments[2] === 'limit')
  const action = await limit()
  assert(action, 'missing Verify action above limit')
  assert.equal(doc.getText(action.range), 'limit')
  assert.equal(action.range.start.line, 10)
  assert.match(action.command.title, /Verify limit/)
  console.log('Verified parser positions and commands')
  const point = doc.positionAt(saved.indexOf('level >'))
  editor.selection = new vscode.Selection(point, point)
  const good = await execute('vox.verifyFunction')
  assert.equal(good?.verified, true, JSON.stringify(good))
  assert.equal(good.name, 'limit')
  assert.equal(good.reused, false)
  assert(good.seconds > 0)
  console.log('Fresh editor seconds', good.seconds)
  assert.equal(good.statement, 'Ensures correct')
  assert.deepEqual(good.included, ['nonnegative', 'correct', 'limit'])
  assert.deepEqual(good.outside.map(item => item.name || item.kind), ['display', 'initializer'])
  assert.match((await limit()).command.title, /Ensures correct/)
  assert.equal(problems().length, 0)
  console.log('Checked a function selected by the cursor and reported scope')
  await execute('vox.openProof')
  const proof = vscode.window.activeTextEditor.document
  assert.equal(path.basename(proof.fileName), 'Code.antt')
  assert.match(proof.getText(), /contract_limit/)
  await vscode.window.showTextDocument(doc, editor.viewColumn)
  const replace = async (from, to) => {
    const offset = doc.getText().indexOf(from)
    assert(offset > 0)
    const range = new vscode.Range(doc.positionAt(offset), doc.positionAt(offset + from.length))
    assert(await editor.edit(edit => edit.replace(range, to)))
  }
  await replace('then 100 else level', 'then 99 else level')
  assert(doc.isDirty)
  assert.match((await limit()).command.title, /Verify limit/)
  assert.equal(await execute(action.command.command, ...action.command.arguments), undefined)
  const link = (await limit()).command
  const bad = await execute(link.command, ...link.arguments)
  assert.equal(bad?.verified, false, JSON.stringify(bad))
  assert.equal(bad.code, 'V110')
  assert.match(bad.message, /101/)
  const diag = await until(() => problems()[0], 'missing counterexample diagnostic')
  assert.equal(diag.code, 'V110')
  assert.equal(diag.range.start.line, 11)
  assert.match(diag.message, /101/)
  console.log('Reported a counterexample from the unsaved edit on line', diag.range.start.line + 1)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  await replace('then 99 else level', 'then 100 else level')
  await until(() => !problems().length, 'diagnostic survived repair')
  const repaired = (await limit()).command
  const check = await execute(repaired.command, ...repaired.arguments)
  assert.equal(check?.verified, true, JSON.stringify(check))
  assert.equal(check.reused, true)
  assert(check.seconds > 0)
  console.log('Reused editor seconds', check.seconds)
  assert.equal(doc.getText(), saved)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  console.log('Verified the repair without changing the saved program')
  await replace('display (limit 101)', 'display (limit 102)')
  const onlyOutput = (await limit()).command
  const unchanged = await execute(onlyOutput.command, ...onlyOutput.arguments)
  assert.equal(unchanged?.verified, true, JSON.stringify(unchanged))
  assert.equal(unchanged.reused, false)
  assert.match(unchanged.replaySource, /^[a-f0-9]{64}$/)
  assert.match(unchanged.work, /Recompiled/)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  console.log('Recompiled a changed initializer and retained the identical proof')
  await replace('display (limit 102)', 'display (limit 101)')
  await replace('let limit n =', 'let limit n = (* cancel *)')
  const cancel = (await limit()).command
  const pending = execute(cancel.command, ...cancel.arguments)
  await until(async () => (await limit())?.command.title.includes('Checking'), 'verification never started')
  await execute('vox.cancel')
  assert.equal(await pending, undefined)
  assert.match((await limit()).command.title, /Verify limit/)
  assert.equal(problems().length, 0)
  console.log('Cancelled the check without displaying a result')
  await replace('let limit n = (* cancel *)', 'let limit n =')
  assert.equal(doc.getText(), saved)
  await doc.save()
  const again = (await limit()).command
  const resumed = await execute(again.command, ...again.arguments)
  assert.equal(resumed?.verified, true, JSON.stringify(resumed))
  assert.equal(resumed.reused, true)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  console.log('Reopened the proof connection')
  if (process.env.VOX_TEST_TYPESEC) {
    await exercisePolicy(ext)
    const dir = vscode.workspace.workspaceFolders[0].uri.fsPath
    const sentinel = path.join(dir, 'recall.ml')
    const source = '(* This is not executable. The demo must use its own selector. *)\n'
    await fs.writeFile(sentinel, source, {flag: 'wx'})
    const story = await execute('vox.runTypeSecDemo')
    assert.equal(story?.programs.length, 11, JSON.stringify(story))
    assert.deepEqual(story.rejected, ['V104', 'V103'])
    assert.equal(story.claims, 82)
    assert.deepEqual(story.kernels, ['new', 'proved'])
    const uri = await execute('vox.typeSecSource', 'Lib.antt', 'source_hidden')
    assert.match(uri, /^vox-typesec:/)
    const proof = vscode.window.activeTextEditor
    assert.ok(proof.document.lineAt(proof.selection.start.line).text.includes('source_hidden :'))
    const original = await execute('vox.typeSecSource', 'recall.ml')
    assert.match(original, /^vox-typesec:/)
    assert.match(vscode.window.activeTextEditor.document.getText(), /disclosure within false/)
    assert.equal(await execute('vox.typeSecSource', 'recall.ml', 'diff'), 'V104')
    assert.equal(await execute('vox.typeSecSource', 'verified.ml', 'diff'), 'V103')
    assert.equal(await execute('vox.typeSecSource', '../recall.ml'), undefined)
    assert.equal(await fs.readFile(sentinel, 'utf8'), source)
    const vault = await execute('vox.runTypeSecExample', 'vox_memory')
    assert.deepEqual(vault, {programs: ['vox_memory'], rejected: [], claims: 0, kernels: []})
    assert.equal(await execute('vox.typeSecSource', 'Lib.antt'), undefined)
    assert.match(await execute('vox.typeSecSource', 'vox_memory'), /^vox-typesec:/)
    console.log('TypeSec passed 11 examples and 82 claims, opened the proof and both diffs, reran just the vault')
  }
  await fs.writeFile(path.join(vscode.workspace.workspaceFolders[0].uri.fsPath, 'success'), 'OK')
}

module.exports = {run}
