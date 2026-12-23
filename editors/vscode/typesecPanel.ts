import * as vscode from 'vscode'
import {documents} from './core/documents.ts'
import type {Options} from './core/types.ts'
import {POLICY, catalog, run} from './typesec.ts'
import type {Lesson} from './typesec.ts'
import * as view from './typesecView.ts'

const {window, workspace, commands, ViewColumn} = vscode

// The proof, both rejected edits and the examples come from the same run.
// Read-only virtual documents keep the demo separate from the open project.
export function install(context: vscode.ExtensionContext, options: () => Options, log: vscode.OutputChannel) {
  let panel: vscode.WebviewPanel | undefined, abort: AbortController | undefined, result: Lesson | undefined
  const register = <A extends any[]>(name: string, f: (...args: A) => unknown) => context.subscriptions.push(commands.registerCommand(name, f))
  const document = documents(context, 'vox-typesec')
  context.subscriptions.push({dispose: () => { abort?.abort(); panel?.dispose() }})

  register('vox.typeSecSource', async (name?: unknown, action?: string) => {
    if (!result || typeof name !== 'string') return
    if (action === 'diff') {
      const row = result.rejected.find(e => e.name === name)
      if (!row) return
      const before = document('original/' + POLICY, row.source)
      const after = document(name + '/' + POLICY, row.edit)
      await commands.executeCommand('vscode.diff', before, after, row.issue.code + ' · ' + row.title,
        {viewColumn: ViewColumn.Beside, preview: true})
      return row.issue.code
    }
    const program = result.native.find(e => e.name === name)
    const body = program?.source || (name === POLICY && result.proof?.source)
    if (!body) return
    const uri = document(program ? name + '.ml' : name, body)
    const editor = await window.showTextDocument(uri, {viewColumn: ViewColumn.Beside, preview: true})
    const line = action ? body.indexOf('let ' + action + ' ') : -1
    if (line >= 0) {
      const at = editor.document.positionAt(line)
      editor.selection = new vscode.Selection(at, at)
      editor.revealRange(editor.selection, vscode.TextEditorRevealType.AtTop)
    }
    return uri.toString()
  })

  async function start(example?: string) {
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
    const draw = (state: view.State) => {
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
            rejected: result.rejected.map(e => e.name), rules: result.proof?.rules.length || 0,
            kernels: result.proof?.kernels || []}
          log.appendLine('TypeSec · ' + JSON.stringify(summary) + ' · ' + seconds + ' s')
          return summary
        } catch (error) {
          const {message} = error as Error
          if (active.signal.aborted) draw({message: 'Demo cancelled. No result recorded.'})
          else {
            log.appendLine('TypeSec · ' + message)
            draw({failure: message})
          }
        } finally {
          cancelled.dispose()
          if (active === abort) abort = undefined
        }
      })
  }
  register('vox.runTypeSecDemo', () => start())
  register('vox.runTypeSecExample', async (name?: string) => {
    if (!name || !catalog.has(name)) {
      const rows = [...catalog].map(([key, label]) => ({key, label, description: key + '.ml'}))
      name = (await window.showQuickPick(rows, {
        placeHolder: 'Run a packaged TypeSec program on local fixtures', matchOnDescription: true}))?.key
    }
    if (name) return start(name)
  })
}
