// Vox's own commands, beside the ones that every tool on the core has.
import fs from 'node:fs/promises'
import path from 'node:path'
import * as vscode from 'vscode'
import {hash} from './core/text.ts'
import type {Tools} from './core/types.ts'
import type {Judged, VoxError} from './report.ts'
import * as typesec from './typesecPanel.ts'

const {window} = vscode

export function commands({context, register, options, log, current, reset}: Tools<Judged>) {
  typesec.install(context, options, log)

  // A copy that the learner can change. It stays as they left it.
  register('openTypeSecPolicy', async () => {
    const folder = path.join(options().cwd, 'example'), dest = path.join(folder, 'privacy.ml')
    await fs.mkdir(folder, {recursive: true, mode: 0o700})
    try {
      await fs.copyFile(context.asAbsolutePath('example/privacy.ml'), dest, fs.constants.COPYFILE_EXCL)
    } catch (error) {
      if ((error as VoxError).code !== 'EEXIST') throw error
    }
    await window.showTextDocument(vscode.Uri.file(dest), {preview: false})
  })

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
