'use strict'

const vscode = require('vscode')
const {description} = require('./protocol')

function leaf(label, icon, detail = '', command) {
  const row = new vscode.TreeItem(label)
  row.iconPath = new vscode.ThemeIcon(icon)
  row.description = detail
  if (command) row.command = command
  return row
}

function group(label, icon, children, expanded = false) {
  const row = leaf(label, icon, String(children.length))
  row.collapsibleState = expanded ? vscode.TreeItemCollapsibleState.Expanded :
    vscode.TreeItemCollapsibleState.Collapsed
  row.children = children
  return row
}

function jump(file, span) {
  return {title: 'Go to source', command: 'vox.goToSource', arguments: [file, span]}
}

const reviewRow = (label, detail = '') => leaf(label, 'checklist', detail,
  {command: 'vox.reviewRule', title: 'Review the rule'})

function compareRows(files) {
  return files.map(({file}) => leaf('Compare ' + file, 'diff', 'Approved · current',
    {command: 'vox.compareRule', title: 'Compare with the approved source', arguments: [file]}))
}

// The definitions a person has to read before approving the promise.
function ruleRows(result, approved, changed) {
  const {review, report} = result
  if (!review) return result.reviewable ? [reviewRow('Review the rule…', 'See what the promise depends on')] : []
  if (review.matched) return [reviewRow('Matches the rule you approved', review.contract.promise)]
  const {contract} = review
  const definitions = Object.keys(contract.definitions).sort().map(key => {
    const [unit, name] = key.split('.')
    const file = report.files.find(f => f.unit === unit)
    const fn = file?.functions.find(f => f.name === name)
    return leaf(key, 'symbol-boolean', fn ? 'Line ' + fn.span[0][0] : '', fn && jump(file.file, fn.span))
  })
  const types = Object.keys(contract.types).sort().map(key => leaf(key, 'symbol-enum', 'Type'))
  const same = approved?.digest === review.digest
  const actions = same ? [leaf('You approved this rule', 'pass')] :
    [...(approved ? compareRows(changed) : []),
      leaf(approved ? 'Approve the new rule' : 'Approve this rule', 'thumbsup', 'Report later changes',
        {command: 'vox.approveRule', title: 'Approve the rule'})]
  const row = group('Rule · ' + contract.promise, 'checklist', [...definitions, ...types, ...actions,
    leaf('Copy the option for a build', 'copy', '--review', {command: 'vox.copyReview', title: 'Copy --review'})], true)
  row.description = 'Read each definition'
  return [row]
}

function checkedRows(result, snapshot, seconds, rule = []) {
  const {target, scope, proof, name, report, confirmed, statement} = result
  const rows = []
  const selected = target.functions.find(fn => fn.name === name)
  const title = confirmed ? 'Verified ' + name : 'No result proof for ' + name
  rows.push(leaf(title, confirmed ? 'verified-filled' : 'info',
    statement, jump(target.file, selected.span)))
  const mode = snapshot.dirty ? 'Unsaved snapshot' : 'Saved source'
  rows.push(leaf(mode, 'file-code', result.work + ' · ' + seconds.toFixed(2) + ' s'))
  rows.push(...rule)
  const included = [], outside = []
  for (const unit of report.files) {
    const rules = unit.role === 'client' ? proof.contracts : proof.dependency?.contracts
    for (const fn of unit.functions) {
      if (fn.outside) continue
      const row = leaf(unit.unit + '.' + fn.name, fn.claims.length ? 'pass' : 'circle-outline',
        description(fn, rules?.[fn.name]), jump(unit.file, fn.span))
      row.tooltip = [unit.file + ' · line ' + fn.span[0][0],
        ...fn.claims.map(c => c.claim)].join('\n')
      included.push(row)
    }
    for (const item of proof.selections?.[unit.unit]?.outside || []) {
      const label = item.name || item.kind
      outside.push(leaf(label, 'circle-slash', unit.file + ' · ' + item.span[0][0], jump(unit.file, item.span)))
    }
  }
  rows.push(group('In scope', 'symbol-function', included, true))
  if (outside.length) rows.push(group('Outside the proof', 'eye-closed', outside, true))
  const rules = proof.contracts?.[name]
  const assumptions = []
  if (rules?.requires) {
    assumptions.push(leaf(rules.requires.name, 'symbol-boolean', 'Required from the caller',
      jump(rules.requires.file || target.file, rules.requires.span)))
  }
  if (proof.callbacks) assumptions.push(leaf('Callbacks', 'info', 'Pure, total and deterministic'))
  if (proof.parallel) assumptions.push(leaf('Parallel runtime', 'info', 'Subject to the scheduler contract'))
  if (proof.wraps?.length) assumptions.push(leaf('Explicit modular arithmetic', 'info', String(proof.wraps.length)))
  if (assumptions.length) rows.push(group('Conditions', 'info', assumptions, true))
  if (scope.exports?.length) rows.push(group('Public interface', 'symbol-interface',
    scope.exports.map(e => leaf(e.name, e.included ? 'symbol-method' : 'eye-closed',
      e.included ? 'In scope' : 'Outside the proof', jump(target.file + 'i', e.span)))))
  rows.push(leaf('Open generated AnTT', 'go-to-file', 'Two kernels · no axioms',
    {command: 'vox.openProof', title: 'Open generated AnTT'}))
  return rows
}

class Results {
  constructor(context) {
    this.changed = new vscode.EventEmitter()
    this.onDidChangeTreeData = this.changed.event
    this.view = vscode.window.createTreeView('vox.results', {treeDataProvider: this})
    context.subscriptions.push(this.view, this.changed)
    this.reset()
  }
  getTreeItem(row) { return row }
  getChildren(row) { return row ? row.children || [] : this.rows }
  getParent() { return undefined }
  set(rows, reveal = false) {
    this.rows = rows
    this.changed.fire()
    if (reveal) this.view.reveal(rows[0], {focus: false, select: false}).then(undefined, () => {})
  }
  reset(reason) {
    const rows = [leaf('Verify a function…', 'verified', '', {command: 'vox.selectFunction', title: 'Select function'})]
    if (reason) rows.unshift(leaf(reason, 'info'))
    this.set(rows)
  }
}

module.exports = {Results, checkedRows, ruleRows, reviewRow, compareRows, leaf, jump}
