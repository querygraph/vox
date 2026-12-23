'use strict'

// Vox's own commands, beside the ones that every tool on the core has.
const vscode = require('vscode')
const fs = require('node:fs/promises')
const path = require('node:path')
const {hash} = require('./core/text')
const runner = require('./runner')

const {window} = vscode

function install({context, register, options, log, current, reset}) {
  require('./typesecPanel').install(context, options, log)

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
      log.appendLine('Setup failed · ' + error.message)
      window.showErrorMessage('Vox setup · ' + error.message.split('\n')[0].slice(0, 240), 'Show Details')
        .then(choice => { if (choice) log.show(true) })
    } finally {
      listener.dispose()
    }
  }))

  async function openExample(name) {
    const folder = path.join(options().cwd, 'example')
    await fs.mkdir(folder, {recursive: true, mode: 0o700})
    const dest = path.join(folder, name)
    try {
      await fs.copyFile(context.asAbsolutePath('example/' + name), dest, fs.constants.COPYFILE_EXCL)
    } catch (error) {
      if (error.code !== 'EEXIST') throw error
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
    const result = current()?.result
    if (!result?.proof) return
    const digest = result.proof.code || result.proof.modules?.['Code.antt']
    try {
      if (!digest || hash(await fs.readFile(result.code)) !== digest) throw Error('proof file changed')
      if (result === current()?.result) await window.showTextDocument(vscode.Uri.file(result.code), vscode.ViewColumn.Beside)
    } catch {
      if (result === current()?.result) reset('The proof file changed · verify again')
    }
  })
}

module.exports = {install}
