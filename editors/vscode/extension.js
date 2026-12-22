'use strict'

const vscode = require('vscode')
const path = require('node:path')
const fs = require('node:fs/promises')
const {Outline} = require('./outline')
const api = require('./protocol')
const runner = require('./runner')
const {Proofs} = require('./proofs')
const {performance} = require('node:perf_hooks')
const snapshots = require('./snapshots')
const {Rules, option, changes, answer} = require('./rules')
const {documents} = require('./documents')
const {Results, checkedRows, ruleRows, reviewRow, compareRows, leaf, jump} = require('./view')

const {window, workspace, commands} = vscode
const setContext = (key, value) => commands.executeCommand('setContext', key, value)
const isSource = doc => doc?.uri.scheme === 'file' && doc.fileName.endsWith('.ml')

function buffer(file) {
  const open = workspace.textDocuments.find(doc => doc.uri.scheme === 'file' && doc.fileName === file)
  if (open) return {text: open.getText(), dirty: open.isDirty}
}

function range(text, span) {
  const [from, to] = span.map(([row, col]) => new vscode.Position(...api.location(row, col, text)))
  return new vscode.Range(from, to)
}

function choose(document, items) {
  const choices = items.map(item => ({label: item.name, item,
    description: 'Line ' + (document.positionAt(item.from).line + 1)}))
  return window.showQuickPick(choices, {title: 'Vox · ' + path.basename(document.fileName),
    placeHolder: 'Choose a function to verify', matchOnDescription: true})
}

async function activate(context) {
  if (!workspace.isTrusted) return
  const cwd = (context.storageUri || context.globalStorageUri).fsPath
  await fs.mkdir(cwd, {recursive: true, mode: 0o700})
  function options() {
    const config = workspace.getConfiguration('vox')
    return {cwd, storage: context.globalStorageUri.fsPath, bundle: context.asAbsolutePath('bin/vox'),
      codeLens: config.get('codeLens', true), checker: config.get('checker', 'automatic'),
      jobs: config.get('jobs', 2), python: config.get('python', ''),
      executable: config.get('executable', ''), toolsFile: config.get('toolsFile', '')}
  }
  let state, requestId = 0
  const proofs = new Proofs()
  const rules = new Rules(context.globalState)
  const approvedText = documents(context, 'vox-approved')
  const results = new Results(context)
  const diagnostics = vscode.languages.createDiagnosticCollection('vox')
  const log = window.createOutputChannel('Vox')
  const status = window.createStatusBarItem('vox.verify', vscode.StatusBarAlignment.Left, 10)
  status.name = 'Vox function verification'
  const outline = new Outline(options, () => state)
  const subscribe = (...items) => context.subscriptions.push(...items)
  const register = (key, f) => subscribe(commands.registerCommand(key, f))

  function update() {
    const doc = window.activeTextEditor?.document
    const active = isSource(doc)
    const current = state && state.file === doc?.fileName ? state : undefined
    setContext('vox.active', !!state || active)
    setContext('vox.running', !!state?.running)
    setContext('vox.hasProof', !!state?.result)
    setContext('vox.canReview', !!state?.result?.reviewable || !!state?.ruleChanged)
    setContext('vox.canApprove', !!state?.result?.review && !state.result.review.matched)
    setContext('vox.hasRule', !!state && !!rules.get(state.file, state.name))
    outline.refresh()
    if (!active) return status.hide()
    status.command = current ? 'vox.showResults' : 'vox.verifyFunction'
    status.text = current?.title || '$(verified) Vox: Verify Function'
    status.tooltip = current ? 'Show proof details for ' + current.name : 'Verify the function at the cursor'
    status.show()
  }

  function reset(reason) {
    const previous = state
    state = undefined
    previous?.abort.abort()
    previous?.watch?.dispose()
    diagnostics.clear()
    results.reset(reason)
    update()
  }

  function invalidate(uri) {
    if (uri.scheme !== 'file') return
    const file = uri.fsPath
    if (file.endsWith('.ml')) outline.forget(file)
    if (path.basename(file) === 'vox.project.json') outline.clear()
    if (!state) return
    if (state.file === file || state.snapshot?.watched.has(file)) reset('Source changed · verify again')
  }

  async function goTo(file, span) {
    const snapshot = state?.snapshot
    if (!snapshot || !Object.hasOwn(snapshot.files, file)) return
    const uri = vscode.Uri.file(path.join(snapshot.directory, file))
    const document = await workspace.openTextDocument(uri)
    if (snapshot !== state?.snapshot) return
    await window.showTextDocument(document, {selection: range(document.getText(), span)})
  }

  function show(attempt) {
    const {result, snapshot, seconds} = attempt
    const approved = rules.get(attempt.file, attempt.name)
    const rule = ruleRows(result, approved, approved ? changes(approved, snapshot) : [])
    results.set(checkedRows(result, snapshot, seconds, rule), true)
    update()
  }

  function problems(error, attempt) {
    const snapshot = attempt.snapshot
    const list = error.diagnostics || []
    const grouped = new Map(), details = []
    for (const d of list) {
      const file = d.path
      if (!snapshot || !Object.hasOwn(snapshot.files, file) || !Array.isArray(d.span)) continue
      const diag = new vscode.Diagnostic(range(snapshot.files[file].toString(), d.span),
        d.message, vscode.DiagnosticSeverity.Error)
      diag.code = d.code
      diag.source = 'Vox'
      if (!grouped.has(file)) grouped.set(file, [])
      grouped.get(file).push(diag)
      details.push(leaf(d.message, 'error', d.code, jump(file, d.span)))
    }
    for (const [file, items] of grouped) {
      diagnostics.set(vscode.Uri.file(path.join(snapshot.directory, file)), items)
    }
    return details
  }

  async function verify(pick, uri, version, requested, inspect = false) {
    // A CodeLens carries its own location. After opening a proof beside
    // the source, VS Code can keep focus in the other editor group.
    const active = window.activeTextEditor
    const editor = uri && active?.document.fileName !== uri.fsPath ?
      window.visibleTextEditors.find(e => e.document.uri.scheme === 'file' && e.document.fileName === uri.fsPath) :
      active
    if (!workspace.isTrusted || !isSource(editor?.document)) {
      window.showInformationMessage('Open a local .ml file in a trusted workspace.')
      return
    }
    const doc = editor.document
    if (version !== undefined && version !== doc.version) {
      window.showInformationMessage('The editor changed. Select a function again.')
      return
    }
    let started = performance.now()
    const ticket = ++requestId
    const selection = editor.selection
    const sourceVersion = doc.version
    const attempt = {file: doc.fileName, name: requested || '', version: sourceVersion,
      abort: new AbortController()}
    const current = () => ticket === requestId && !attempt.abort.signal.aborted &&
      doc.version === sourceVersion && !doc.isClosed
    let approved
    try {
      const parsed = await outline.get(doc)
      if (!current()) return
      if (!parsed.items.length) throw Error('No supported top-level function found in this .ml file.')
      let fn = requested ? parsed.items.find(item => item.name === requested) :
        !pick && api.atSelection(parsed.items, doc.offsetAt(selection.start), doc.offsetAt(selection.end))
      if (requested && !fn) throw Error('The selected function has changed. Verify again.')
      if (!fn) {
        fn = (await choose(doc, parsed.items))?.item
        started = performance.now()
      }
      if (!fn || !current()) return
      attempt.name = fn.name
      const snapshot = await snapshots.capture(doc.fileName, parsed.data, buffer)
      if (!current()) return
      reset()
      state = attempt
      attempt.running = true
      attempt.snapshot = snapshot
      attempt.title = '$(sync~spin) Vox: Checking ' + fn.name
      const pattern = new vscode.RelativePattern(vscode.Uri.file(snapshot.directory), '*')
      attempt.watch = workspace.createFileSystemWatcher(pattern)
      for (const on of ['onDidChange', 'onDidCreate', 'onDidDelete']) attempt.watch[on](invalidate)
      update()
      // Reviewing asks what the rule says now. Verifying holds it to the approval.
      approved = inspect ? undefined : rules.get(attempt.file, fn.name)
      const review = inspect ? api.unit(snapshot.file) + '.' + fn.name : approved && option(approved)
      const settings = options()
      const tool = await runner.tools(settings)
      if (state !== attempt) return
      const destination = runner.destination(tool)
      log.appendLine('Checking ' + snapshot.file + ' · ' + fn.name + ' · AnTT ' + destination)
      results.set([leaf('Checking ' + fn.name, 'loading~spin', destination)], true)
      const report = await window.withProgress({location: vscode.ProgressLocation.Notification,
        title: 'Vox · Verifying ' + fn.name, cancellable: true}, async (progress, token) => {
        const listener = token.onCancellationRequested(() => {
          if (state === attempt) reset('Verification cancelled')
        })
        const step = message => {
          if (state !== attempt || !current()) return
          progress.report({message})
          log.appendLine('  ' + message)
        }
        try {
          return await snapshots.withSources(cwd, snapshot, args =>
            proofs.check(tool, settings, args, fn.name, attempt.abort.signal, step, review))
        } finally { listener.dispose() }
      })
      if (state !== attempt || !current()) return
      const fresh = await snapshots.capture(doc.fileName, parsed.data, buffer)
      if (state !== attempt) return
      if (!snapshots.same(snapshot, fresh)) return reset('Inputs changed · verify again')
      const result = api.verified(report, snapshot, fn.name)
      result.review = answer(report, review)
      attempt.result = result
      attempt.running = false
      attempt.title = result.confirmed ? '$(verified-filled) Vox: ' + fn.name + ' · ' + result.statement :
        '$(info) Vox: No direct claim for ' + fn.name
      log.appendLine(attempt.title + '\n' + result.proof.directory)
      const seconds = (performance.now() - started) / 1000
      log.appendLine(result.work + ' · ' + seconds.toFixed(2) + ' s')
      attempt.seconds = seconds
      show(attempt)
      return {verified: result.confirmed, name: fn.name, statement: result.statement,
        included: result.scope.included, outside: result.scope.outside, reused: report.reused, seconds,
        replaySource: report.replaySource, work: result.work,
        rule: result.review && {digest: result.review.digest, matched: result.review.matched,
          definitions: Object.keys(result.review.contract.definitions)}}
    } catch (error) {
      if (!current()) return
      log.appendLine(error.stack || String(error))
      const diagnostic = error.diagnostics?.[0]
      // Vox compares the rule after the proof, so this proof has passed.
      const ruleChanged = !!approved && diagnostic?.code === 'V306'
      if (ruleChanged && diagnostic.expected) {
        diagnostic.message = 'The proof passes, but the rule for ' + attempt.name + ' is not the one you approved.'
      }
      const reason = ruleChanged ? 'Approved rule changed' : diagnostic?.code === 'V110' ? 'Counterexample' :
        diagnostic?.code === 'V201' ? 'Unsupported code' : 'Check incomplete'
      if (state === attempt) {
        attempt.running = false
        attempt.title = '$(error) Vox: ' + reason
        attempt.ruleChanged = ruleChanged
        const rows = problems(error, attempt)
        if (ruleChanged) {
          rows.push(...compareRows(changes(approved, attempt.snapshot)), reviewRow('Review the new rule…'),
            leaf('Forget the approval', 'trash', '', {command: 'vox.forgetRule', title: 'Forget the approval'}))
        }
        const seconds = (performance.now() - started) / 1000
        results.set([leaf(reason, 'warning', attempt.name + ' · ' + seconds.toFixed(2) + ' s'), ...rows,
          leaf('Show details', 'output', '', {command: 'vox.showOutput', title: 'Show details'})], true)
        update()
      }
      const message = (diagnostic?.message || error.message || String(error)).slice(0, 450)
      const open = 'Show details'
      window.showWarningMessage('Vox · ' + message, open).then(w => { if (w === open) log.show(true) })
      return {verified: false, code: diagnostic?.code || error.code, message}
    } finally {
      if (state === attempt && attempt.running) reset('Source changed · verify again')
    }
  }

  subscribe(status, diagnostics, log, outline, proofs,
    vscode.languages.registerCodeLensProvider({scheme: 'file', pattern: '**/*.ml'}, outline),
    window.onDidChangeActiveTextEditor(update),
    workspace.onDidChangeTextDocument(e => { if (e.contentChanges.length) invalidate(e.document.uri) }),
    workspace.onDidCloseTextDocument(doc => invalidate(doc.uri)),
    workspace.onDidSaveTextDocument(doc => invalidate(doc.uri)),
    workspace.onDidChangeConfiguration(event => {
      if (event.affectsConfiguration('vox')) { proofs.dispose(); outline.clear(); reset('Settings changed · verify again') }
    }), {dispose: () => { state?.watch?.dispose(); state?.abort.abort() }})
  register('vox.verifyFunction', (...args) => verify(false, ...args))
  register('vox.selectFunction', () => verify(true))
  register('vox.reviewRule', async () => {
    const now = state
    if (!now?.result?.reviewable && !now?.ruleChanged) return
    const uri = vscode.Uri.file(now.file)
    if (!window.visibleTextEditors.some(e => e.document.uri.toString() === uri.toString())) {
      await window.showTextDocument(uri, {preview: false})
    }
    if (now === state) return verify(false, uri, now.version, now.name, true)
  })
  register('vox.approveRule', async () => {
    const now = state, review = now?.result?.review
    if (!review || review.matched) return
    await rules.approve(now.file, now.name, review, now.snapshot)
    if (now === state) show(now)
    return review.digest
  })
  register('vox.forgetRule', async () => {
    const now = state
    if (!now) return
    await rules.forget(now.file, now.name)
    if (now === state) reset('Approval removed · verify again')
  })
  register('vox.copyReview', async () => {
    const review = state?.result?.review
    if (!review) return
    const text = '--review ' + option({function: review.contract.function, digest: review.digest})
    await vscode.env.clipboard.writeText(text)
    window.setStatusBarMessage('Vox · Copied the review option', 3000)
    return text
  })
  register('vox.compareRule', async file => {
    const rule = state?.snapshot && rules.get(state.file, state.name)
    const change = rule && changes(rule, state.snapshot).find(c => c.file === file)
    if (!change) return
    await commands.executeCommand('vscode.diff', approvedText('approved/' + file, change.before),
      approvedText('current/' + file, change.after), 'Approved rule · ' + file, {preview: true})
    return change
  })
  register('vox.checkSetup', () => window.withProgress({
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
  require('./typesecPanel').install(context, options, log)
  async function openExample(name) {
    const folder = path.join(cwd, 'example')
    await fs.mkdir(folder, {recursive: true, mode: 0o700})
    const dest = path.join(folder, name)
    try {
      await fs.copyFile(context.asAbsolutePath('example/' + name), dest, fs.constants.COPYFILE_EXCL)
    } catch (error) {
      if (error.code !== 'EEXIST') throw error
    }
    await window.showTextDocument(vscode.Uri.file(dest), {preview: false})
  }
  register('vox.openExample', () => openExample('volume.ml'))
  register('vox.openTypeSecPolicy', () => openExample('privacy.ml'))
  register('vox.goToSource', goTo)
  register('vox.showOutput', () => log.show(true))
  register('vox.cancel', () => {
    requestId++
    if (state?.running) reset('Verification cancelled')
  })
  register('vox.showResults', () => commands.executeCommand('vox.results.focus'))
  register('vox.openProof', async () => {
    const result = state?.result
    if (!result) return
    const digest = result.proof.code || result.proof.modules?.['Code.antt']
    try {
      if (!digest || api.hash(await fs.readFile(result.code)) !== digest) throw Error('proof file changed')
      if (result === state?.result) await window.showTextDocument(vscode.Uri.file(result.code), vscode.ViewColumn.Beside)
    } catch {
      if (result === state?.result) reset('The proof file changed · verify again')
    }
  })
  update()
}

module.exports = {activate}
