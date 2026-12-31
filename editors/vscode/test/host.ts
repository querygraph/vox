// These tests execute the packaged extension against the real compiler and
// checkers. They only edit files created by the isolated test profile.
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import path from 'node:path'
import * as vscode from 'vscode'

// Each caller knows what its command gives back.
const execute = (command: string, ...args: unknown[]): Thenable<any> => vscode.commands.executeCommand(command, ...args)
/** Click a link above a function. */
const follow = (link: vscode.Command) => execute(link.command, ...link.arguments || [])
const wait = (ms: number) => new Promise(resolve => setTimeout(resolve, ms))

async function until<T>(action: () => T | Promise<T>, message: string): Promise<NonNullable<T>> {
  for (let i = 0; i < 100; i++) {
    const value = await action()
    if (value) return value
    await wait(100)
  }
  assert.fail(message)
}

type Extension = vscode.Extension<unknown>

async function openPolicy(ext: Extension) {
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
      const lenses: vscode.CodeLens[] = await execute('vscode.executeCodeLensProvider', doc.uri, 20)
      return lenses.find(l => l.command?.command === 'vox.verifyFunction' &&
        l.command.arguments?.[2] === 'search')?.command
    }, 'missing Verify search')
    return follow(link)
  }
  const replace = async (from: string, to: string) => {
    const at = doc.getText().indexOf(from)
    assert(at > 0, from)
    const change = new vscode.WorkspaceEdit()
    change.replace(doc.uri, new vscode.Range(doc.positionAt(at), doc.positionAt(at + from.length)), to)
    assert(await vscode.workspace.applyEdit(change))
  }
  return {editor, doc, pathOnDisk, example, saved, check, replace}
}

async function exerciseReview(ext: Extension) {
  const {doc, pathOnDisk, saved, check, replace} = await openPolicy(ext)
  const problems = () => vscode.languages.getDiagnostics(doc.uri).filter(d => d.source === 'Vox')
  const first = await check()
  assert.equal(first?.verdict, 'proved', JSON.stringify(first))
  // The rule comes with the proof, and nobody has approved it yet.
  assert.equal(first.rule, 'new')
  assert.equal(await execute('vox.approveRule', true), first.digest)
  const exported = vscode.Uri.file(path.join(path.dirname(pathOnDisk), 'vox-approvals.json'))
  await execute('vox.exportApprovals', exported)
  const approvals = JSON.parse(await fs.readFile(exported.fsPath, 'utf8'))
  assert.deepEqual([approvals.format, approvals.tool, approvals.rules.length], ['approved-rules-1', 'vox', 1])
  const [entry] = approvals.rules
  assert.deepEqual([entry.file, entry.function, entry.digest], [path.basename(pathOnDisk), first.id, first.digest])
  assert(entry.contract.promise && entry.contract.definitions.length)
  assert(!JSON.stringify(approvals).includes(path.dirname(pathOnDisk)))
  assert.equal(await execute('vox.copyReview'), '--review Privacy.search=' + first.digest)
  // A comment moves the rule without changing it.
  await replace('let correct within', '(* Who may know? *)\nlet correct within')
  const quiet = await check()
  assert.equal(quiet?.verdict, 'proved', JSON.stringify(quiet))
  assert.deepEqual([quiet.rule, quiet.digest], ['approved', first.digest])
  await replace('(* Who may know? *)\n', '')
  // The leaking search satisfies a weaker rule with the same name.
  await replace('disclosure within false', 'disclosure within true')
  await replace('false, Suppress -> true', 'false, Redact -> true')
  const weak = await check()
  assert.deepEqual([weak?.verdict, weak?.rule], ['proved', 'changed'], JSON.stringify(weak))
  assert.notEqual(weak.digest, first.digest)
  assert.match((await until(() => problems()[0], 'missing changed rule')).message, /not the one you approved/)
  const change = await execute('vox.compareRule', 'privacy.ml')
  assert.equal(change.before, saved)
  assert.equal(change.after, doc.getText())
  await execute('workbench.action.closeActiveEditor')
  // Reading the new rule isn't an approval.
  assert.equal((await check()).rule, 'changed')
  await replace('disclosure within true', 'disclosure within false')
  await replace('false, Redact -> true', 'false, Suppress -> true')
  assert.equal(doc.getText(), saved)
  assert.equal((await check()).rule, 'approved')
  await execute('vox.forgetRule')
  assert.equal((await check()).rule, 'new')
  // The exported file brings the approval back, for the same rule only.
  const none = {approved: [], changed: [], gone: [], kept: [], uncompared: [], unverified: []}
  const take = () => execute('vox.importApprovals', exported, [first.id])
  assert.deepEqual(await take(), {...none, approved: [first.id]})
  assert.equal((await check()).rule, 'approved')
  await execute('vox.forgetRule')
  await replace('disclosure within false', 'disclosure within true')
  await replace('false, Suppress -> true', 'false, Redact -> true')
  assert.equal((await check()).rule, 'new')
  assert.deepEqual(await take(), {...none, changed: [first.id]})
  assert.equal((await check()).rule, 'changed')
  await execute('vox.forgetRule')
  await replace('disclosure within true', 'disclosure within false')
  await replace('false, Redact -> true', 'false, Suppress -> true')
  assert.equal(doc.getText(), saved)
  await fs.unlink(exported.fsPath)
  await doc.save()
  console.log('Reviewed and approved a rule, then caught a weaker one with a passing proof')
}

async function exercisePolicy(ext: Extension) {
  const {editor, doc, pathOnDisk, example, saved, check, replace} = await openPolicy(ext)
  const correct = await check()
  assert.equal(correct?.verdict, 'proved', JSON.stringify(correct))
  assert.equal(correct.sentence, 'Ensures correct')
  assert.deepEqual(correct.facts.included, ['disclosure', 'correct', 'search'])
  await replace('disclosure within false', 'disclosure within true')
  const wrong = await check()
  assert.equal(wrong?.verdict, 'open', JSON.stringify(wrong))
  assert.equal(wrong.problems[0].code, 'V302')
  assert.match(wrong.problems[0].message, /search false/)
  assert.equal(await fs.readFile(pathOnDisk, 'utf8'), saved)
  await replace('disclosure within true', 'disclosure within false')
  assert.equal((await check())?.verdict, 'proved')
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

export async function run() {
  const ext = vscode.extensions.getExtension('querygraph.vox')
  assert(ext && vscode.workspace.isTrusted)
  await ext.activate()
  if (process.env.VOX_TEST_TOOLS) {
    await vscode.workspace.getConfiguration('vox').update('toolsFile', process.env.VOX_TEST_TOOLS, vscode.ConfigurationTarget.Global)
  }
  const setup = await execute('vox.checkSetup')
  assert.equal(setup?.ready, true, setup?.message)
  assert.deepEqual(setup.rows.map((row: {label: string}) => row.label), ['OxCaml', 'AnTT'])
  assert.match(setup.rows[1].detail, /both kernels/)
  console.log('Checked the native compiler and both kernels before opening a file')
  await execute('vox.openExample')
  const editor = vscode.window.activeTextEditor!
  const doc = editor.document
  const file = doc.uri.fsPath
  const saved = await fs.readFile(file, 'utf8')
  assert.equal(path.basename(file), 'volume.ml')
  assert.notEqual(path.join(ext.extensionPath, 'example/volume.ml'), file)
  assert.equal(doc.getText(), saved)
  const problems = () => vscode.languages.getDiagnostics(doc.uri).filter(d => d.source === 'Vox')
  const limit = async () => {
    const lenses: vscode.CodeLens[] = await execute('vscode.executeCodeLensProvider', doc.uri, 20)
    const lens = lenses.find(l => l.command?.command === 'vox.verifyFunction' && l.command.arguments?.[2] === 'limit')
    assert(lens?.command, 'missing Verify action above limit')
    return {range: lens.range, command: lens.command}
  }
  const action = await limit()
  assert.equal(doc.getText(action.range), 'limit')
  assert.equal(action.range.start.line, 10)
  assert.match(action.command.title, /Verify limit/)
  console.log('Verified parser positions and commands')
  const point = doc.positionAt(saved.indexOf('level >'))
  // Nothing was verified here yet, so there is no rule to approve, whatever the answer.
  assert.equal(await execute('vox.approveRule', true), undefined)
  editor.selection = new vscode.Selection(point, point)
  const good = await execute('vox.verifyFunction')
  assert.equal(good?.verdict, 'proved', JSON.stringify(good))
  assert.equal(good.id, 'limit')
  assert.equal(good.facts.reused, false)
  assert(good.seconds > 0)
  console.log('Fresh editor seconds', good.seconds)
  assert.equal(good.sentence, 'Ensures correct')
  assert.deepEqual(good.facts.included, ['nonnegative', 'correct', 'limit'])
  assert.deepEqual(good.facts.outside.map((item: {name?: string, kind?: string}) => item.name || item.kind), ['display', 'initializer'])
  assert.match((await limit()).command.title, /Ensures correct/)
  assert.equal(problems().length, 0)
  console.log('Checked a function selected by the cursor and reported scope')
  await execute('vox.openProof')
  const proof = vscode.window.activeTextEditor!.document
  assert.equal(path.basename(proof.fileName), 'Code.antt')
  assert.match(proof.getText(), /contract_limit/)
  await vscode.window.showTextDocument(doc, editor.viewColumn)
  const replace = async (from: string, to: string) => {
    const offset = doc.getText().indexOf(from)
    assert(offset > 0)
    const range = new vscode.Range(doc.positionAt(offset), doc.positionAt(offset + from.length))
    assert(await editor.edit(edit => edit.replace(range, to)))
  }
  await replace('then 100 else level', 'then 99 else level')
  assert(doc.isDirty)
  assert.match((await limit()).command.title, /Verify limit/)
  assert.equal(await follow(action.command), undefined)
  const link = (await limit()).command
  const bad = await follow(link)
  assert.equal(bad?.verdict, 'refuted', JSON.stringify(bad))
  assert.equal(bad.problems[0].code, 'V110')
  assert.match(bad.problems[0].message, /101/)
  const diag = await until(() => problems()[0], 'missing counterexample diagnostic')
  assert.equal(diag.code, 'V110')
  assert.equal(diag.range.start.line, 11)
  assert.match(diag.message, /101/)
  console.log('Reported a counterexample from the unsaved edit on line', diag.range.start.line + 1)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  await replace('then 99 else level', 'then 100 else level')
  await until(() => !problems().length, 'diagnostic survived repair')
  const repaired = (await limit()).command
  const check = await follow(repaired)
  assert.equal(check?.verdict, 'proved', JSON.stringify(check))
  assert.equal(check.facts.reused, true)
  assert(check.seconds > 0)
  console.log('Reused editor seconds', check.seconds)
  assert.equal(doc.getText(), saved)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  console.log('Verified the repair without changing the saved program')
  await replace('display (limit 101)', 'display (limit 102)')
  const onlyOutput = (await limit()).command
  const unchanged = await follow(onlyOutput)
  assert.equal(unchanged?.verdict, 'proved', JSON.stringify(unchanged))
  assert.equal(unchanged.facts.reused, false)
  assert.match(unchanged.facts.replaySource, /^[a-f0-9]{64}$/)
  assert.match(unchanged.facts.work, /Recompiled/)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  console.log('Recompiled a changed initializer and retained the identical proof')
  await replace('display (limit 102)', 'display (limit 101)')
  await replace('let limit n =', 'let limit n = (* cancel *)')
  const cancel = (await limit()).command
  const pending = follow(cancel)
  await until(async () => (await limit()).command.title.includes('Checking'), 'verification never started')
  await execute('vox.cancel')
  assert.equal(await pending, undefined)
  assert.match((await limit()).command.title, /Verify limit/)
  assert.equal(problems().length, 0)
  console.log('Cancelled the check without displaying a result')
  await replace('let limit n = (* cancel *)', 'let limit n =')
  assert.equal(doc.getText(), saved)
  await doc.save()
  const again = (await limit()).command
  const resumed = await follow(again)
  assert.equal(resumed?.verdict, 'proved', JSON.stringify(resumed))
  assert.equal(resumed.facts.reused, true)
  assert.equal(await fs.readFile(file, 'utf8'), saved)
  console.log('Reopened the proof connection')
  await exerciseReview(ext)
  if (process.env.VOX_TEST_TYPESEC) {
    await exercisePolicy(ext)
    const dir = vscode.workspace.workspaceFolders![0].uri.fsPath
    const sentinel = path.join(dir, 'policy.ml')
    const source = '(* This is not executable. The demo must use its own policy. *)\n'
    await fs.writeFile(sentinel, source, {flag: 'wx'})
    const story = await execute('vox.runTypeSecDemo')
    assert.equal(story?.programs.length, 11, JSON.stringify(story))
    assert.deepEqual(story.rejected, ['leak', 'hint'])
    assert.equal(story.rules, 4)
    assert.deepEqual(story.kernels, ['new', 'proved'])
    const uri = await execute('vox.typeSecSource', 'policy.ml', 'finds_what_is_allowed')
    assert.match(uri, /^vox-typesec:/)
    const rule = vscode.window.activeTextEditor!
    assert.ok(rule.document.lineAt(rule.selection.start.line).text.startsWith('let finds_what_is_allowed'))
    assert.equal(await execute('vox.typeSecSource', 'leak', 'diff'), 'V302')
    assert.equal(await execute('vox.typeSecSource', 'hint', 'diff'), 'V302')
    assert.equal(await execute('vox.typeSecSource', '../policy.ml'), undefined)
    assert.equal(await fs.readFile(sentinel, 'utf8'), source)
    const vault = await execute('vox.runTypeSecExample', 'vox_memory')
    assert.deepEqual(vault, {programs: ['vox_memory'], rejected: [], rules: 0, kernels: []})
    assert.equal(await execute('vox.typeSecSource', 'policy.ml'), undefined)
    assert.match(await execute('vox.typeSecSource', 'vox_memory'), /^vox-typesec:/)
    console.log('TypeSec passed 11 examples and 4 rules, opened a rule and both diffs, reran just the vault')
  }
  await fs.writeFile(path.join(vscode.workspace.workspaceFolders![0].uri.fsPath, 'success'), 'OK')
}
