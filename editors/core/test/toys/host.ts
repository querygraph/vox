// Several tools in one extension, in a real VS Code. ../../dev/try.ts starts it.
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import path from 'node:path'
import * as vscode from 'vscode'
import {exported} from '../../approvals.ts'
import {out, tin, toy} from './extension.ts'

const execute = (command: string, ...args: unknown[]): Thenable<any> => vscode.commands.executeCommand(command, ...args)

async function until<T>(action: () => T | Promise<T>, message: string) {
  for (let i = 0; i < 100; i++) {
    const value = await action()
    if (value) return value as Exclude<T, undefined | false>
    await new Promise(resolve => setTimeout(resolve, 100))
  }
  throw new assert.AssertionError({message})
}

export async function run() {
  const folder = vscode.workspace.workspaceFolders![0].uri.fsPath
  await fs.writeFile(path.join(folder, 'a.toy'), 'first = yes ; big\n')
  await fs.writeFile(path.join(folder, 'b.tin'), 'only = yes\n')
  const open = async (name: string) => {
    const doc = await vscode.workspace.openTextDocument(path.join(folder, name))
    await vscode.window.showTextDocument(doc)
    return doc
  }
  const links = async (doc: vscode.TextDocument): Promise<vscode.CodeLens[]> => execute('vscode.executeCodeLensProvider', doc.uri, 20)

  // One tool couldn't start. Nothing of it stays, and the one after it is there.
  const {failed} = await vscode.extensions.getExtension('test.toys')!.activate()
  assert.deepEqual(failed, ['bad'])
  const known = await vscode.commands.getCommands(true)
  assert.deepEqual(['toy', 'bad', 'tin'].map(id => known.includes(id + '.verifyFunction')), [true, false, true])

  // Each verifies the files of its own language, and has no link in the other's.
  const a = await open('a.toy')
  const first = await execute('toy.verifyFunction', a.uri, a.version, 'first')
  assert.deepEqual([first.verdict, first.title], ['proved', '$(verified-filled) Toy: first · yes'])
  const b = await open('b.tin')
  const only = await execute('tin.verifyFunction', b.uri, b.version, 'only')
  assert.deepEqual([only.verdict, only.title], ['proved', '$(verified-filled) Tin: only · yes'])
  for (const [doc, id] of [[a, 'toy.'], [b, 'tin.']] as const) {
    const commands = (await links(doc)).map(link => link.command!.command)
    assert.ok(commands.length && commands.every(command => command.startsWith(id)), commands.join(' '))
  }

  // Each has a folder of its own in the extension, and folders of its own for what it keeps.
  const examples: string[] = [await execute('toy.openExample'), await execute('tin.openExample')]
  assert.deepEqual(await Promise.all(examples.map(file => fs.readFile(file, 'utf8'))), ['one = yes ; toy\n', 'one = yes ; tin\n'])
  assert.deepEqual(examples.map(file => path.basename(path.dirname(path.dirname(file)))), ['toy', 'tin'])
  assert.deepEqual([toy, tin].map(each => path.basename(each.seen.options!.cwd)), ['toy', 'tin'])
  assert.deepEqual([toy, tin].map(each => path.basename(each.seen.context!.extensionPath)), ['toy', 'tin'])
  assert.equal(tin.seen.context!.asAbsolutePath('example.tin'), path.join(tin.seen.context!.extensionPath, 'example.tin'))
  // What a tool has none of its own of is the extension's.
  assert.equal(tin.seen.context!.extension.id, 'test.toys')
  assert.ok(tin.seen.context!.globalState.keys())

  // In the extension as people have it, no caller answers for the person. Whoever approves a rule is asked, and so is whoever takes
  // approved rules from a file, whatever the command was given.
  assert.equal(out.seen.context!.extensionMode, vscode.ExtensionMode.Production)
  await fs.writeFile(path.join(folder, 'c.out'), 'first = yes ; big\n')
  const c = await open('c.out')
  const verify = () => execute('out.verifyFunction', c.uri, c.version, 'first')
  const found = await verify()
  assert.equal(found.rule, 'new')
  // VS Code shows no dialog during a test, and says which one it refused. So the question was asked, and nobody answered it.
  await assert.rejects(async () => execute('out.approveRule', true), /Approve the rule for first/)
  assert.equal((await verify()).rule, 'new', 'a caller approved a rule in the person\'s place')
  // The file is what another editor would export for this rule.
  const target = vscode.Uri.file(path.join(folder, 'out-approvals.json'))
  await fs.writeFile(target.fsPath, exported('out', undefined, 'c.out', {first: {digest: found.digest}}))
  let ended = false
  const taken = execute('out.importApprovals', target, ['first']).then((given: unknown) => { ended = true; return given })
  // Nobody answers the question here. It is closed as soon as it is there.
  await until(async () => { await execute('workbench.action.closeQuickOpen'); return ended }, 'the question about the rules to approve stayed open')
  assert.equal(await taken, undefined, 'a caller approved a rule in the person\'s place')
  assert.equal((await verify()).rule, 'new')

  // A setting of one tool is nothing to the other.
  const closed = [toy.seen.disposed, tin.seen.disposed]
  await vscode.workspace.getConfiguration('toy').update('loud', true, vscode.ConfigurationTarget.Global)
  await until(() => toy.seen.disposed > closed[0], 'a tool was not closed when its setting changed')
  assert.equal(tin.seen.disposed, closed[1], 'a tool was closed for a setting of another')
  assert.deepEqual(await execute('toy.checkSetup'), {ready: false, message: 'Too loud.'})
  assert.equal((await execute('tin.checkSetup')).ready, true)
  await fs.writeFile(path.join(folder, 'success'), '')
}
