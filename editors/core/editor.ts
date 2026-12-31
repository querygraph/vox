// Everything about verifying in an editor that isn't about one language. An adapter supplies the rest.
// types.ts says what an adapter has, and test/toy/adapter.ts is the smallest one.
import {constants} from 'node:fs'
import fs from 'node:fs/promises'
import path from 'node:path'
import {performance} from 'node:perf_hooks'
import * as vscode from 'vscode'
import {commands, window, workspace} from 'vscode'
import {Approvals, changes, exported, imported, met, standing} from './approvals.ts'
import type {Met} from './approvals.ts'
import {documents} from './documents.ts'
import {settingKeys, settingsOf} from './manifest.ts'
import {Outline} from './outline.ts'
import * as snapshots from './snapshots.ts'
import * as text from './text.ts'
import type {Item} from './text.ts'
import type {Adapter, Failure, Found, FunctionList, Options, Place, Problem, Result, Row, Snapshot} from './types.ts'
import {checked, each, headline, summary, verdicts} from './verdicts.ts'
import {Results} from './view.ts'

/** A request to verify. It has no `id` until a function is chosen. */
interface Attempt {file: string, id?: string, shown: string, whole: boolean, abort: AbortController, running: boolean}

/** The check that the editor shows. It has a result once it is done. */
interface State<F extends Found> extends Attempt {
  id: string
  snapshot: Snapshot
  capture: () => Promise<Snapshot>
  title: string
  items: Item[]
  watches?: vscode.FileSystemWatcher[]
  timer?: NodeJS.Timeout
  result?: Result<F>
  seconds?: number
}
type Done<F extends Found> = State<F> & {result: Result<F>, seconds: number}

function visible(file: string) {
  const open = workspace.textDocuments.find(doc => doc.uri.scheme === 'file' && doc.fileName === file)
  if (open) return {text: open.getText(), dirty: open.isDirty}
}

// VS Code's watchers can miss a change, above all when they are new. So we also compare the files for as long as a result is shown:
// first after this many milliseconds, then at this interval, or more seldom if reading the files is slow.
const FIRST = 500, OFTEN = 3000

const toRange = (content: string, place: Place) => {
  const [from, to] = text.range(content, place)
  return new vscode.Range(...from, ...to)
}

export async function install<L extends FunctionList, R, F extends Found>(context: vscode.ExtensionContext, adapter: Adapter<L, R, F>) {
  if (!workspace.isTrusted) return
  const {id, name} = adapter
  const cwd = (context.storageUri || context.globalStorageUri).fsPath
  await fs.mkdir(cwd, {recursive: true, mode: 0o700})
  const options = (): Options => ({cwd, storage: context.globalStorageUri.fsPath, extension: context.extensionPath,
    ...Object.fromEntries(settingsOf(id, settingKeys(context.extension.packageJSON.contributes.configuration))
      .map(([key, name]) => [name, workspace.getConfiguration().get(key)]))})
  const isSource = (doc?: vscode.TextDocument): doc is vscode.TextDocument => doc?.uri.scheme === 'file' && doc.fileName.endsWith(adapter.extension)
  const setContext = (key: string, value: boolean) => commands.executeCommand('setContext', id + '.' + key, value)

  let state: State<F> | undefined, ticket = 0
  const approvals = new Approvals(context.globalState, id)
  const approvedText = documents(context, id + '-approved')
  const results = new Results(context, adapter)
  const diagnostics = vscode.languages.createDiagnosticCollection(id)
  const log = window.createOutputChannel(name)
  const status = window.createStatusBarItem(id + '.verify', vscode.StatusBarAlignment.Left, 10)
  status.name = name + ' function verification'
  const outline = new Outline(adapter, options, () => state, id => where(id))
  const subscribe = (...items: vscode.Disposable[]) => context.subscriptions.push(...items)
  const register = (key: string, f: (...args: any[]) => unknown) => subscribe(commands.registerCommand(id + '.' + key, f))

  const isDone = (now: State<F>): now is Done<F> => !!now.result
  // For a whole file, there is no one rule to read and approve.
  const rule = () => state?.result && !state.whole ? adapter.rule?.(state.result, state.id) : undefined
  const approved = () => state && !state.whole ? approvals.get(state.file, state.id) : undefined
  // One check can give many functions a verdict, and each has its own approval.
  const where = (id: string) => standing(state?.result && adapter.rule?.(state.result, id), state && approvals.get(state.file, id))

  function update() {
    const doc = window.activeTextEditor?.document, active = isSource(doc)
    const current = state && state.file === doc?.fileName ? state : undefined
    const now = standing(rule(), approved())
    setContext('active', !!state || active)
    setContext('running', !!state?.running)
    setContext('hasResult', !!state?.result)
    setContext('canApprove', !!state?.result && ['new', 'changed'].includes(now))
    setContext('hasRule', !!approved())
    outline.refresh()
    if (!active) return status.hide()
    status.command = id + (current ? '.showResults' : '.verifyFunction')
    status.text = current?.title || '$(verified) ' + name + ': Verify Function'
    status.tooltip = current ? 'Show the details for ' + current.shown : 'Verify the function at the cursor'
    status.show()
  }

  function reset(reason?: string) {
    const previous = state
    state = undefined
    previous?.abort.abort()
    previous?.watches?.forEach(watch => watch.dispose())
    clearTimeout(previous?.timer)
    diagnostics.clear()
    results.reset(reason)
    update()
  }

  function invalidate(uri: vscode.Uri) {
    if (uri.scheme !== 'file') return
    outline.forget(uri.fsPath)
    if (adapter.affectsOutline?.(uri.fsPath)) outline.clear()
    if (state && (state.file === uri.fsPath || state.snapshot?.watched.has(uri.fsPath))) reset('Source changed · verify again')
  }

  // The system can report a write late, or a write of the same text. Only other bytes make a result stale.
  async function compare(now: State<F>) {
    const same = await now.capture().then(taken => snapshots.same(now.snapshot, taken), () => false)
    if (!same && state === now) now.snapshot.watched.forEach(file => invalidate(vscode.Uri.file(file)))
  }

  function keepComparing(now: State<F>, wait: number) {
    now.timer = setTimeout(async () => {
      const start = performance.now()
      await compare(now)
      if (state === now) keepComparing(now, Math.max(OFTEN, 20 * (performance.now() - start)))
    }, wait)
  }

  const written = (uri: vscode.Uri) => state?.snapshot?.watched.has(uri.fsPath) ? compare(state) : invalidate(uri)

  function report(problems: Problem[], snapshot: Snapshot) {
    const grouped = new Map<string, vscode.Diagnostic[]>()
    for (const problem of problems) {
      const {file} = problem.place
      if (!Object.hasOwn(snapshot.files, file)) continue
      const severity = problem.severe ? vscode.DiagnosticSeverity.Error : vscode.DiagnosticSeverity.Warning
      const found = new vscode.Diagnostic(toRange(snapshot.files[file].toString(), problem.place), problem.message, severity)
      Object.assign(found, {source: name, code: problem.code})
      grouped.set(file, [...(grouped.get(file) || []), found])
    }
    diagnostics.clear()
    for (const [file, found] of grouped) diagnostics.set(vscode.Uri.file(path.join(snapshot.directory, file)), found)
  }

  // What a person has to do about the rule, with everything they need to read.
  function ruleRows(now: State<F>): Row[] {
    const current = rule(), saved = approved(), where = standing(current, saved)
    if (where === 'none') return []
    // A mark from an exported file came without the text that was approved, so there is nothing to compare.
    const compare = saved && !saved.elsewhere ? changes(saved, now.snapshot).map(({file}) =>
      ({label: 'Compare ' + file, icon: 'diff', detail: 'Approved · current', run: 'compareRule', arguments: [file]})) : []
    const told = saved?.contract === undefined ? '' : JSON.stringify(saved.contract)
    const from = saved?.elsewhere ? [{label: 'Approved elsewhere', icon: 'file', detail: 'From an exported file · ' + told, tooltip: told}] : []
    const forget = {label: 'Forget the approval', icon: 'trash', run: 'forgetRule'}
    if (where === 'unknown') return [{label: 'The rule you approved wasn\'t compared', icon: 'question', detail: '', children: [...compare, ...from, forget]}]
    if (where === 'removed') return [{label: 'The rule you approved is gone', icon: 'warning', children: [...compare, ...from, forget], open: true, detail: ''}]
    if (!current) return []
    if (where === 'approved') return [{label: 'Matches the rule you approved', icon: 'pass', detail: current.title, children: [...current.rows, forget]}]
    const changed = where === 'changed'
    return [{label: changed ? 'The rule you approved has changed' : 'Review the rule', icon: changed ? 'warning' : 'checklist', detail: current.title, open: true,
      children: [...current.rows, ...compare, ...from,
        {label: changed ? 'Approve the new rule' : 'Approve this rule', icon: 'thumbsup', detail: 'Report later changes', run: 'approveRule'}, ...(changed ? [forget] : [])]}]
  }

  // An approval that no longer holds is a problem at the function, even when its proof passes.
  function problems(now: Done<F>): Problem[] {
    const broken = Object.entries(now.result.functions).filter(([id, found]) => found.place && ['changed', 'removed'].includes(where(id)))
    return [...now.result.problems, ...broken.map(([id, found]) => ({place: found.place!, severe: true, code: 'approval',
      message: where(id) === 'changed' ? 'The rule for ' + id + ' is not the one you approved.' : 'The rule you approved for ' + id + ' is gone.'}))]
  }

  function showFile(now: Done<F>, reveal: boolean) {
    // The functions of the file itself. A check can also give those of others.
    const all = each(now.items, now.result.functions), {verdict, sentence} = summary(all.map(item => item.found))
    const tops = all.map(({id, has, found}) => headline(found, has ? where(id) : 'none'))
    const icon = verdict === 'proved' && all.some(({id}) => ['changed', 'removed', 'unknown'].includes(where(id))) ? 'warning' : verdicts[verdict].icon
    now.title = '$(' + icon + ') ' + name + ': ' + now.shown + ' · ' + sentence
    report(problems(now), now.snapshot)
    results.set([{label: now.shown, icon, detail: sentence, open: true, children: all.map(({id, shown, has}, i) =>
      ({label: shown, icon: tops[i].icon, detail: tops[i].sentence, ...(has ? {run: 'showFunction', arguments: [id]} : {})}))}, ...about(now)], reveal)
    update()
    return {verdict, sentence, functions: Object.fromEntries(all.map(({id, found}) => [id, found.verdict]))}
  }

  const about = (now: Done<F>): Row[] => [
    {label: now.snapshot.dirty ? 'Unsaved snapshot' : 'Saved source', icon: 'file-code', detail: now.seconds.toFixed(1) + ' s'}, ...now.result.rows]

  function show(now: Done<F>, reveal = true) {
    const found = now.result.functions[now.id], top = headline(found, where(now.id))
    now.title = '$(' + top.icon + ') ' + name + ': ' + now.shown + ' · ' + top.sentence
    report(problems(now), now.snapshot)
    results.set([{label: now.shown, icon: top.icon, detail: found.sentence, place: found.place},
      ...ruleRows(now), ...(found.rows || []),
      ...about(now)], reveal)
    update()
  }

  async function choose(doc: vscode.TextDocument, items: Item[]) {
    const choices = items.map(item => ({label: item.shown, item, description: 'Line ' + (doc.positionAt(item.from).line + 1)}))
    return (await window.showQuickPick(choices, {title: name + ' · ' + path.basename(doc.fileName),
      placeHolder: 'Choose a function to verify', matchOnDescription: true}))?.item
  }

  async function verify(pick: boolean, uri?: vscode.Uri, version?: number, requested?: string, whole = false) {
    // A link carries its own place, since the focus can be in another group.
    const active = window.activeTextEditor
    const editor = uri && active?.document.fileName !== uri.fsPath ?
      window.visibleTextEditors.find(e => e.document.uri.toString() === uri.toString()) : active
    const doc = editor?.document
    if (!editor || !isSource(doc)) return void window.showInformationMessage('Open a local ' + adapter.extension + ' file first.')
    if (version !== undefined && version !== doc.version) return void window.showInformationMessage('The file changed. Choose a function again.')
    const mine = ++ticket, at = doc.version, selection = editor.selection
    const attempt: Attempt = {file: doc.fileName, id: requested, shown: requested || 'the file', whole, abort: new AbortController(), running: true}
    const current = () => mine === ticket && !attempt.abort.signal.aborted && doc.version === at && !doc.isClosed
    let started = performance.now()
    try {
      const {data, items} = await outline.get(doc)
      if (!current()) return
      if (!items.length) throw Error(name + ' finds no function in this file.')
      let item = whole ? items[0] : requested ? items.find(f => f.id === requested) :
        !pick && text.atSelection(items, doc.offsetAt(selection.start), doc.offsetAt(selection.end))
      if (requested && !item) throw Error('That function has changed. Verify again.')
      if (!item) {
        item = await choose(doc, items)
        started = performance.now()
      }
      if (!item || !current()) return
      const capture = async () => {
        const {directory, file, names, optional} = await adapter.capture({file: doc.fileName, outline: data})
        const taken = await snapshots.capture(directory, file, names, visible, optional)
        if (adapter.agrees && !adapter.agrees(taken, data)) {
          outline.forget(doc.fileName)  // so that the next try reads the project again
          throw Error('The files changed. Verify again.')
        }
        return taken
      }
      const snapshot = await capture()
      if (!current()) return
      reset()
      const shown = whole ? path.basename(doc.fileName) : item.shown
      const now: State<F> = Object.assign(attempt, {id: item.id, shown, items, snapshot, capture, title: '$(sync~spin) ' + name + ': Checking ' + shown})
      state = now
      now.watches = [...new Set([...snapshot.watched].map(file => path.dirname(file)))].map(folder => {
        const watch = workspace.createFileSystemWatcher(new vscode.RelativePattern(vscode.Uri.file(folder), '*'))
        for (const on of ['onDidChange', 'onDidCreate', 'onDidDelete'] as const) watch[on](written)
        return watch
      })
      update()
      results.set([{label: 'Checking ' + shown, icon: 'loading~spin'}], true)
      log.appendLine('Checking ' + snapshot.file + (whole ? '' : ' · ' + shown))
      const raw = await window.withProgress({location: vscode.ProgressLocation.Notification,
        title: name + ' · Verifying ' + shown, cancellable: true}, async (progress, token) => {
        const listener = token.onCancellationRequested(() => { if (state === attempt) reset('Verification cancelled') })
        const say = (message: string) => {
          if (state !== attempt) return
          progress.report({message})
          log.appendLine('  ' + message)
        }
        try {
          return await adapter.check({snapshot, id: item.id, options: options(), signal: attempt.abort.signal, progress: say})
        } finally { listener.dispose() }
      })
      if (state !== attempt || !current()) return
      if (!snapshots.same(snapshot, await capture())) return reset('Source changed · verify again')
      if (state !== attempt) return
      const result = checked(adapter.read(raw, snapshot, item.id), item.id)
      const found = result.functions[item.id]
      const done: Done<F> = Object.assign(now, {result, running: false, seconds: (performance.now() - started) / 1000})
      keepComparing(done, FIRST)
      if (whole) {
        const all = showFile(done, true)
        log.appendLine('  ' + all.sentence + ' · ' + done.seconds.toFixed(1) + ' s')
        return {...all, title: done.title, problems: problems(done), seconds: done.seconds}
      }
      log.appendLine('  ' + found.sentence + ' · ' + done.seconds.toFixed(1) + ' s')
      show(done)
      return {id: item.id, verdict: found.verdict, sentence: found.sentence, rule: standing(rule(), approved()),
        title: done.title, digest: rule()?.digest, problems: problems(done), facts: found.facts, seconds: done.seconds}
    } catch (thrown) {
      if (!current()) return
      const error = thrown as Failure
      log.appendLine(error.stack || String(error))
      const message = (error.message || String(error)).slice(0, 450)
      if (state && state === attempt) {
        Object.assign(state, {running: false, title: '$(question) ' + name + ': No verdict'})
        report(error.problems || [], state.snapshot)
        results.set([{label: 'No verdict', icon: 'question', detail: attempt.shown},
          ...(error.problems || []).map(p => ({label: p.message, icon: 'error', place: p.place})),
          {label: 'Show details', icon: 'output', run: 'showOutput'}], true)
        update()
      }
      window.showWarningMessage(name + ' · ' + message, 'Show details', ...(adapter.setup ? ['Check setup'] : []))
        .then(choice => choice === 'Check setup' ? commands.executeCommand(id + '.checkSetup') : choice && log.show(true))
      return {id: attempt.id, verdict: 'unknown', message, problems: error.problems || []}
    } finally {
      if (state === attempt && attempt.running) reset('Source changed · verify again')
    }
  }

  subscribe(status, diagnostics, log, outline,
    vscode.languages.registerCodeLensProvider({scheme: 'file', pattern: '**/*' + adapter.extension}, outline),
    window.onDidChangeActiveTextEditor(update),
    window.onDidChangeWindowState(now => { if (now.focused && state?.result) compare(state) }),
    workspace.onDidChangeTextDocument(e => { if (e.contentChanges.length) invalidate(e.document.uri) }),
    workspace.onDidCloseTextDocument(doc => invalidate(doc.uri)),
    workspace.onDidChangeConfiguration(e => {
      if (!e.affectsConfiguration(id)) return
      adapter.dispose?.()
      outline.clear()
      reset('Settings changed · verify again')
    }),
    {dispose: () => { state?.watches?.forEach(watch => watch.dispose()); clearTimeout(state?.timer); state?.abort.abort(); adapter.dispose?.() }})
  register('verifyFunction', (...args: [uri?: vscode.Uri, version?: number, requested?: string]) => verify(false, ...args))
  register('selectFunction', () => verify(true))
  register('verifyFile', () => verify(false, undefined, undefined, undefined, true))
  // From the list of a whole file to one function, with its rule and its reasons.
  register('showFunction', async (key: string) => {
    const now = state, item = now?.items.find(item => item.id === key)
    if (!now || !isDone(now) || !item || !Object.hasOwn(now.result.functions, key)) return
    Object.assign(now, {id: key, shown: item.shown, whole: false})
    show(now)
    const {place} = now.result.functions[key]
    if (place) await commands.executeCommand(id + '.goToSource', place)
    return now.title
  })
  register('checkSetup', async () => {
    if (!adapter.setup) return
    if (state?.running) return void window.showInformationMessage('Wait until the verification ends, or cancel it first.')
    reset()
    const abort = new AbortController()
    try {
      const rows = await window.withProgress({location: vscode.ProgressLocation.Notification, title: name + ' · Checking the setup', cancellable: true}, (progress, token) => {
        token.onCancellationRequested(() => abort.abort())
        return adapter.setup!({options: options(), signal: abort.signal, progress: message => { progress.report({message}); log.appendLine('  ' + message) }})
      })
      if (!state) results.set([{label: name + ' is ready', icon: 'pass', open: true, children: rows}], true)
      window.showInformationMessage(name + ' is ready.', ...(adapter.example ? ['Open an example'] : []))
        .then(choice => { if (choice) commands.executeCommand(id + '.openExample') })
      return {ready: true, rows}
    } catch (thrown) {
      if (abort.signal.aborted) return
      const message = (thrown as Failure).message.slice(0, 450)
      log.appendLine(message)
      if (!state) results.set([{label: name + ' isn\'t ready', icon: 'error', detail: message, tooltip: message}, {label: 'Check again', icon: 'refresh', run: 'checkSetup'}], true)
      window.showWarningMessage(name + ' · ' + message, 'Show details').then(choice => { if (choice) log.show(true) })
      return {ready: false, message}
    }
  })
  // A copy that the person can change. It stays as they left it.
  register('openExample', async () => {
    if (!adapter.example) return
    const folder = path.join(context.globalStorageUri.fsPath, 'example'), target = path.join(folder, path.basename(adapter.example))
    await fs.mkdir(folder, {recursive: true})
    await fs.copyFile(path.join(context.extensionPath, adapter.example), target, constants.COPYFILE_EXCL)
      .catch((error: Failure) => { if (error.code !== 'EEXIST') throw error })
    await window.showTextDocument(await workspace.openTextDocument(target))
    return target
  })
  // Records that a person read this rule and agrees with it. The question shows the rule once more, whoever calls this: the button,
  // a key or another extension. Otherwise a project could approve its own rules. `yes` answers the question, and counts only in a test
  // of the extension. A row that runs a command is something to do, and no part of the rule.
  register('approveRule', async (yes?: unknown) => {
    const now = state, current = rule()
    if (!now || !current || !['new', 'changed'].includes(standing(current, approved()))) return
    const lines = (rows: Row[], indent: string): string[] => rows.filter(row => !row.run)
      .flatMap(row => [indent + row.label + (row.detail ? '  ' + row.detail : ''), ...lines(row.children || [], indent + '  ')])
    const detail = [current.title, ...lines(current.rows, ''), '', 'Approve it once you have read all of this. ' + name + ' reports any later change.']
    const agreed = context.extensionMode === vscode.ExtensionMode.Test && typeof yes === 'boolean' ? yes
      : await window.showInformationMessage(name + ' · Approve the rule for ' + now.id + '?', {modal: true, detail: detail.join('\n')}, 'Approve') === 'Approve'
    // The answer is about the rule that was shown.
    if (!agreed || now !== state || rule()?.digest !== current.digest) return
    await approvals.approve(now.file, now.id, current, now.snapshot)
    if (now === state && isDone(now)) show(now)
    return current.digest
  })
  register('forgetRule', async () => {
    const now = state
    if (!now) return
    await approvals.forget(now.file, now.id)
    if (now === state && isDone(now)) show(now)
  })
  // Writes the approvals of the functions in this file for a build to check.
  register('exportApprovals', async (target?: vscode.Uri) => {
    const now = state
    if (!now?.result) return
    const source = vscode.Uri.file(now.file)
    const root = workspace.getWorkspaceFolder(source)?.uri || vscode.Uri.file(path.dirname(now.file))
    target ||= await window.showSaveDialog({title: name + ' · Export approved rules', filters: {JSON: ['json']},
      defaultUri: vscode.Uri.joinPath(root, id + '-approvals.json')})
    if (!target || now !== state) return
    const before = await fs.readFile(target.fsPath, 'utf8').catch((error: Failure) => {
      if (error.code !== 'ENOENT') throw error
      return undefined
    })
    const file = path.relative(path.dirname(target.fsPath), now.file).split(path.sep).join('/')
    const all = Object.fromEntries(Object.keys(now.result.functions).map(key => [key, approvals.get(now.file, key)]))
    await fs.writeFile(target.fsPath, exported(id, before, file, all))
    window.setStatusBarMessage(name + ' · Exported the approved rules', 3000)
    return target
  })
  // Takes approved rules of this file's functions from an exported file. That happens only when a person asks, and each rule is compared
  // with the code as it is. One that is the same is shown as the tool reads it now, and counts once the person says yes to it.
  // One that isn't is marked: it shows as changed or gone, and can't count as approved. A rule of a function that this check said nothing
  // about is named as not verified yet, so that nobody takes the import for whole.
  // `yes` names the rules to approve without asking, and counts only in a test of the extension. In the extension that people have, the
  // person chooses them, whoever calls this. Otherwise a project could call it, and approve its own rules.
  register('importApprovals', async (source?: vscode.Uri, yes?: string[]) => {
    const now = state
    if (!now || !isDone(now)) return void window.showInformationMessage('Verify the file first. Each approved rule is compared with the code as it is.')
    if (context.extensionMode !== vscode.ExtensionMode.Test) yes = undefined
    const root = workspace.getWorkspaceFolder(vscode.Uri.file(now.file))?.uri || vscode.Uri.file(path.dirname(now.file))
    source ||= (await window.showOpenDialog({title: name + ' · Import approved rules', filters: {JSON: ['json']},
      defaultUri: vscode.Uri.joinPath(root, id + '-approvals.json')}))?.[0]
    if (!source || now !== state) return
    const file = path.relative(path.dirname(source.fsPath), now.file).split(path.sep).join('/')
    const from = imported(id, await fs.readFile(source.fsPath, 'utf8'), file)
    const has = (key: string) => Object.hasOwn(now.result.functions, key), listed = new Set(now.items.map(item => item.id))
    // Every rule that the file has for this source: first those of the functions in the result, in its order, and then the others.
    // Of the others, a function that the source no longer has is gone, and one that it has wasn't verified.
    const names = [...Object.keys(now.result.functions).filter(key => Object.hasOwn(from, key)), ...Object.keys(from).filter(key => !has(key))]
    const all = names.map(key => {
      const current = has(key) ? adapter.rule?.(now.result, key) : undefined
      return {key, current, how: met(current, from[key], approvals.get(now.file, key), has(key) || !listed.has(key))}
    })
    const same = all.filter(each => each.how === 'same')
    yes ||= !same.length ? [] : (await window.showQuickPick(same.map(({key, current}) => ({label: key, detail: current!.title})), {canPickMany: true,
      title: name + ' · The code has the same rule as ' + path.basename(source.fsPath), placeHolder: 'Choose the rules that you approve'}))?.map(item => item.label)
    if (!yes || now !== state) return
    for (const {key, current, how} of all) {
      if (how === 'same' && yes.includes(key)) await approvals.approve(now.file, key, current!, now.snapshot)
      if (how === 'changed' || how === 'gone') await approvals.mark(now.file, key, from[key])
    }
    if (now === state) now.whole ? showFile(now, false) : show(now, false)
    const of = (how: Met) => all.filter(each => each.how === how).map(each => each.key)
    const taken = {approved: of('same').filter(key => yes!.includes(key)), changed: of('changed'), gone: of('gone'), kept: of('kept'), uncompared: of('uncompared'),
      unverified: of('unverified')}
    const said = [taken.approved.length + ' approved', ...([['changed', 'changed since'], ['gone', 'gone'], ['kept', 'kept as approved here'],
      ['uncompared', 'not compared'], ['unverified', 'not verified yet']] as const).filter(([part]) => taken[part].length)
      .map(([part, words]) => taken[part].length + ' ' + words + ': ' + taken[part].join(', '))]
    const message = name + ' · ' + (all.length ? said.join(' · ') : path.basename(source.fsPath) + ' has no rule for ' + path.basename(now.file))
    if (taken.changed.length || taken.gone.length || taken.unverified.length) window.showWarningMessage(message)
    else window.setStatusBarMessage(message, 5000)
    return taken
  })
  register('compareRule', async (file: string) => {
    const now = state, saved = approved()
    const change = now && saved && changes(saved, now.snapshot).find(c => c.file === file)
    if (!change) return
    await commands.executeCommand('vscode.diff', approvedText('approved/' + file, change.before),
      approvedText('current/' + file, change.after), 'Approved rule · ' + file, {preview: true})
    return change
  })
  register('goToSource', async (place: Place) => {
    const snapshot = state?.snapshot
    if (!snapshot || !Object.hasOwn(snapshot.files, place.file)) return
    const doc = await workspace.openTextDocument(vscode.Uri.file(path.join(snapshot.directory, place.file)))
    if (snapshot === state?.snapshot) await window.showTextDocument(doc, {selection: toRange(doc.getText(), place)})
  })
  register('showOutput', () => log.show(true))
  register('showResults', () => commands.executeCommand(id + '.results.focus'))
  register('cancel', () => {
    ticket++
    if (state?.running) reset('Verification cancelled')
  })
  // An adapter's own commands get the current result. They can drop it, and never change it.
  adapter.commands?.({context, reset, register, options, log, window, current: () => state?.result && {id: state.id, result: state.result, snapshot: state.snapshot}})
  update()
}

// What a tool sees of an extension that it shares with others: a folder of its own in the extension, with its id for a name,
// and folders of its own for what it keeps. What it adds is its own to take away. The rest is the extension's.
function apart(context: vscode.ExtensionContext, folder: string, subscriptions: vscode.Disposable[]): vscode.ExtensionContext {
  const inside = (uri: vscode.Uri) => vscode.Uri.joinPath(uri, folder)
  const own: Record<string | symbol, unknown> = {
    subscriptions,
    extensionUri: inside(context.extensionUri),
    extensionPath: path.join(context.extensionPath, folder),
    asAbsolutePath: (relative: string) => path.join(context.extensionPath, folder, relative),
    globalStorageUri: inside(context.globalStorageUri),
    globalStoragePath: path.join(context.globalStorageUri.fsPath, folder),
    storageUri: context.storageUri && inside(context.storageUri),
    storagePath: context.storageUri && path.join(context.storageUri.fsPath, folder)
  }
  // VS Code's own object can't be changed, so a plain one stands in front of it.
  return new Proxy({} as vscode.ExtensionContext, {
    get: (_, key) => key in own ? own[key] : Reflect.get(context, key, context),
    has: (_, key) => key in own || key in context
  })
}

/**
 * Installs the tools of an extension that has several. Each sees a folder of its own in the extension, with its id for
 * a name, and folders of its own for what it keeps. One that can't start says so, and the others work.
 * Returns the ids of those that couldn't.
 */
export async function installAll(context: vscode.ExtensionContext, adapters: Adapter<any, any, any>[]) {
  const failed: string[] = []
  for (const adapter of adapters) {
    const own: vscode.Disposable[] = []
    const drop = () => { for (const each of own.splice(0).reverse()) each.dispose() }
    try {
      await install(apart(context, adapter.id, own), adapter)
      context.subscriptions.push({dispose: drop})
    } catch (thrown) {
      // Nothing of it stays, so that no command of it is there and does nothing.
      drop()
      failed.push(adapter.id)
      const message = adapter.name + ' could not start: ' + String((thrown as Failure).message || thrown).slice(0, 450)
      const log = window.createOutputChannel(adapter.name)
      log.appendLine(message)
      context.subscriptions.push(log)
      window.showWarningMessage(message, 'Show details').then(choice => { if (choice) log.show(true) })
    }
  }
  return failed
}
