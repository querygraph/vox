// Vox's own commands, beside the ones that every tool on the core has.
import fs from 'node:fs/promises'
import path from 'node:path'
import * as vscode from 'vscode'
import {hash} from './core/text.ts'
import type {Tools} from './core/types.ts'
import type {Judged, VoxError} from './report.ts'
import * as runner from './runner.ts'
import * as typesec from './typesecPanel.ts'

const {window} = vscode

export function commands({context, register, options, log, current, reset}: Tools<Judged>) {
  typesec.install(context, options, log)

  register('checkSetup', () => window.withProgress({
    location: vscode.ProgressLocation.Notification,
    title: 'Vox · Testing OxCaml and both AnTT kernels', cancellable: true
  }, async (_, token) => {
    const abort = new AbortController()
    const listener = token.onCancellationRequested(() => abort.abort())
    try {
      const settings = options()
      const tool = await runner.tools(settings)
      const route = runner.destination(tool)
      log.appendLine('Testing OxCaml and AnTT · ' + route)
      const checks = await runner.checkSetup(tool, settings, abort.signal)
      if (token.isCancellationRequested) return
      for (const [name, item] of Object.entries(checks)) log.appendLine(name + ' · ' + item.detail)
      window.showInformationMessage('Vox is ready. OxCaml compiled a native object. Both AnTT kernels passed · ' + route)
      return checks
    } catch (error) {
      if (token.isCancellationRequested) return
      const {message} = error as Error
      log.appendLine('Setup failed · ' + message)
      window.showErrorMessage('Vox setup · ' + message.split('\n')[0].slice(0, 240), 'Show Details')
        .then(choice => { if (choice) log.show(true) })
      return
    } finally {
      listener.dispose()
    }
  }))

  async function openExample(name: string) {
    const folder = path.join(options().cwd, 'example')
    await fs.mkdir(folder, {recursive: true, mode: 0o700})
    const dest = path.join(folder, name)
    try {
      await fs.copyFile(context.asAbsolutePath('example/' + name), dest, fs.constants.COPYFILE_EXCL)
    } catch (error) {
      if ((error as VoxError).code !== 'EEXIST') throw error
    }
    await window.showTextDocument(vscode.Uri.file(dest), {preview: false})
  }
  register('openExample', () => openExample('volume.ml'))
  register('openTypeSecPolicy', () => openExample('privacy.ml'))

  register('copyReview', async () => {
    const now = current(), review = now?.result.functions[now.id].review
    if (!review) return
    const text = '--review ' + review.contract.function + '=' + review.digest
    await vscode.env.clipboard.writeText(text)
    window.setStatusBarMessage('Vox · Copied the review option', 3000)
    return text
  })

  register('openProof', async () => {
    const now = current()
    const {report, code} = now?.result.functions[now.id] || {}
    if (!now || !report || !code) return
    const isCurrent = () => current()?.result === now.result
    const digest = report.evidence.code || report.evidence.modules?.['Code.antt']
    try {
      if (!digest || hash(await fs.readFile(code)) !== digest) throw Error('proof file changed')
      if (isCurrent()) await window.showTextDocument(vscode.Uri.file(code), {viewColumn: vscode.ViewColumn.Beside})
    } catch {
      if (isCurrent()) reset('The proof file changed · verify again')
    }
  })
}
