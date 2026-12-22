'use strict'

const vscode = require('vscode')
const {hash} = require('./protocol')
const {catalog, files, run} = require('./typesec')
const view = require('./typesecView')
const {window, workspace, commands, Uri, ViewColumn} = vscode

// The proof, both rejected edits and the examples come from the same run.
// Read-only virtual documents keep the demo separate from the open project.
function install(context, options, log) {
  let panel, abort, result
  const texts = new Map()
  const register = (name, f) => context.subscriptions.push(commands.registerCommand(name, f))
  const scheme = 'vox-typesec'
  const document = (filename, text) => {
    const uri = Uri.from({scheme, path: '/' + filename, query: hash(text)})
    texts.set(uri.toString(), text)
    return uri
  }
  context.subscriptions.push(workspace.registerTextDocumentContentProvider(scheme, {
    provideTextDocumentContent: uri => texts.get(uri.toString())
  }), workspace.onDidCloseTextDocument(doc => {
    if (doc.uri.scheme === scheme) texts.delete(doc.uri.toString())
  }), {dispose: () => { abort?.abort(); panel?.dispose() }})

  register('vox.typeSecSource', async (name, action) => {
    if (!result || typeof name !== 'string') return
    if (action === 'diff') {
      const row = result.rejected.find(e => e.name === name)
      if (!row) return
      const before = document('original/' + name, row.source)
      const after = document('rejected/' + name, row.edit)
      await commands.executeCommand('vscode.diff', before, after, row.issue.code + ' · ' + name,
        {viewColumn: ViewColumn.Beside, preview: true})
      return row.issue.code
    }
    const program = result.native.find(e => e.name === name)
    const body = program?.source || (files.includes(name) && result.proof?.files[name])
    if (!body) return
    const uri = document(program ? name + '.ml' : name, body)
    const editor = await window.showTextDocument(uri, {viewColumn: ViewColumn.Beside, preview: true})
    if (action === 'source_hidden' && name === 'Lib.antt') {
      const line = body.indexOf('source_hidden :')
      if (line >= 0) {
        const pos = editor.document.positionAt(line)
        editor.selection = new vscode.Selection(pos, pos)
        editor.revealRange(editor.selection, vscode.TextEditorRevealType.AtTop)
      }
    }
    return uri.toString()
  })

  async function start(example) {
    if (panel) panel.reveal()
    if (abort || !workspace.isTrusted) return
    if (!panel) {
      panel = window.createWebviewPanel('vox.typeSec', 'Vox · TypeSec', ViewColumn.Active,
        {enableScripts: false, enableCommandUris: view.commands, localResourceRoots: []})
      panel.onDidDispose(() => {
        panel = result = undefined
        abort?.abort()
        abort = undefined
      })
    }
    const active = new AbortController()
    abort = active
    result = undefined
    const draw = state => {
      if (active === abort && panel) panel.webview.html = view.render(state)
    }
    draw({running: true, message: 'Preparing the packaged examples…'})
    const then = Date.now()
    const title = example ? catalog.get(example) : 'Run the TypeSec demo'
    return window.withProgress({title, location: vscode.ProgressLocation.Notification, cancellable: true},
      async (progress, token) => {
        const cancelled = token.onCancellationRequested(() => active.abort())
        try {
          const checked = await run(options(), example, active.signal, message => {
            if (active !== abort) return
            progress.report({message})
            draw({running: true, message})
          })
          if (active !== abort || active.signal.aborted) return
          result = checked
          const seconds = ((Date.now() - then) / 1000).toFixed(1)
          draw({result, seconds})
          const summary = {programs: result.native.map(e => e.name),
            rejected: result.rejected.map(e => e.issue.code), claims: result.proof?.claims.length || 0,
            kernels: result.proof?.kernels || []}
          log.appendLine('TypeSec · ' + JSON.stringify(summary) + ' · ' + seconds + ' s')
          return summary
        } catch (error) {
          if (active.signal.aborted) draw({message: 'Demo cancelled. No result recorded.'})
          else {
            log.appendLine('TypeSec · ' + error.message)
            draw({failure: error.message})
          }
        } finally {
          cancelled.dispose()
          if (active === abort) abort = undefined
        }
      })
  }
  register('vox.runTypeSecDemo', () => start())
  register('vox.runTypeSecExample', async name => {
    if (!catalog.has(name)) {
      const rows = [...catalog].map(([key, label]) => ({key, label, description: key + '.ml'}))
      name = (await window.showQuickPick(rows, {
        placeHolder: 'Run a packaged TypeSec program on local fixtures', matchOnDescription: true}))?.key
    }
    if (name) return start(name)
  })
}

module.exports = {install}
