'use strict'

const vscode = require('vscode')
const api = require('./protocol')
const runner = require('./runner')

// All commands and CodeLens use the same parsed buffer and source digest.
// Parse after a pause in typing. Only an explicit user command starts a proof.
class Outline {
  constructor(options, result) {
    this.options = options
    this.result = result
    this.cache = new Map()
    this.changed = new vscode.EventEmitter()
    this.onDidChangeCodeLenses = this.changed.event
  }

  get(document) {
    const file = document.fileName, version = document.version
    const old = this.cache.get(file)
    if (old?.document === document && old.version === version) return old.parsed
    this.forget(file)
    const abort = new AbortController()
    const text = document.getText(), config = this.options()
    const parsed = runner.tools(config)
      .then(tool => runner.run(tool, config, ['functions', file, '--stdin'], Buffer.from(text), abort.signal))
      .then(data => {
        abort.signal.throwIfAborted()
        return {data, items: api.functions(text, data), version}
      })
    this.cache.set(file, {parsed, version, abort, document})
    parsed.catch(() => {
      if (this.cache.get(file)?.parsed === parsed) this.cache.delete(file)
    })
    return parsed
  }

  forget(file) {
    this.cache.get(file)?.abort.abort()
    this.cache.delete(file)
  }

  refresh() { this.changed.fire() }
  clear() {
    for (const file of this.cache.keys()) this.forget(file)
    this.refresh()
  }
  dispose() {
    for (const file of this.cache.keys()) this.forget(file)
    this.changed.dispose()
  }

  async provideCodeLenses(document, token) {
    if (!vscode.workspace.isTrusted || !this.options().codeLens) return []
    const version = document.version
    if (document.isDirty) await new Promise(resolve => setTimeout(resolve, 400))
    if (token.isCancellationRequested || version !== document.version || document.isClosed) return []
    try {
      const {items} = await this.get(document)
      if (token.isCancellationRequested || version !== document.version) return []
      const state = this.result()
      return items.map(item => {
        const range = new vscode.Range(document.positionAt(item.nameStart), document.positionAt(item.nameEnd))
        const active = state?.file === document.fileName && state.name === item.name
        const title = active ? state.title : '$(verified) Vox: Verify ' + item.name
        return new vscode.CodeLens(range, {
          title, command: 'vox.verifyFunction', arguments: [document.uri, version, item.name],
          tooltip: 'Verify ' + item.name + ' and its dependencies in this version of the file.'
        })
      })
    } catch {
      // Never emit diagnostics from the navigation parser. The explicit
      // command can surface a syntax or tool failure on the current version.
      return []
    }
  }
}

module.exports = {Outline}
