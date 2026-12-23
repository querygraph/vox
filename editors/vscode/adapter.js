'use strict'

// What the shared editor needs to know about OxCaml and Vox. protocol.js
// decides what counts as a proof. This file only presents its answer.
const path = require('node:path')
const protocol = require('./protocol')
const runner = require('./runner')
const sources = require('./sources')
const {Proofs} = require('./proofs')
const {rows, ruleRows} = require('./rows')

const settings = options => ({...options, bundle: path.join(options.extension, 'bin/vox')})

// Only a concrete input shows that code is wrong. An open proof doesn't.
const outcomes = {
  V110: ['refuted', 'Counterexample'],
  V302: ['open', 'Not proved'],
  V303: ['open', 'Needs a written proof'],
  V402: ['open', 'The proof budget ran out'],
  V201: ['unknown', 'Unsupported code'],
  V202: ['unknown', 'The file does not compile']
}

function failed(diagnostics, snapshot, id) {
  const [verdict, sentence] = outcomes[diagnostics[0].code] || ['unknown', 'Check incomplete']
  const issues = diagnostics.map(d => ({message: d.message, code: d.code, severe: true,
    place: Object.hasOwn(snapshot.files, d.path) && Array.isArray(d.span) ? {file: d.path, span: d.span} : undefined}))
  return {functions: {[id]: {verdict, sentence, place: issues[0].place, facts: {code: diagnostics[0].code}}},
    problems: issues.filter(issue => issue.place),
    rows: [...issues.map(({message, code, place}) => ({label: message, icon: 'error', detail: code, place})),
      {label: 'Show details', icon: 'output', run: 'showOutput'}]}
}

function create(proofs = new Proofs()) {
  return {
    id: 'vox', name: 'Vox', extension: '.ml',

    async outline({file, text, options, signal}) {
      const config = settings(options), tool = await runner.tools(config)
      const data = await runner.run(tool, config, ['functions', file, '--stdin'], Buffer.from(text), signal)
      if (data.format !== 'vox-functions-1') throw Error('This extension needs another version of Vox.')
      return data
    },

    capture: sources.capture,
    agrees: sources.agrees,
    // The project file says which libraries each module uses.
    affectsOutline: filename => path.basename(filename) === sources.PLAN,

    async check({snapshot, id, options, signal, progress}) {
      const config = settings(options), tool = await runner.tools(config)
      progress('Using AnTT · ' + runner.destination(tool))
      try {
        return await sources.stage(config.cwd, snapshot, file =>
          proofs.check(tool, config, file, id, signal, progress))
      } catch (error) {
        if (!error.diagnostics) throw error
        return {diagnostics: error.diagnostics}
      }
    },

    read(report, snapshot, id) {
      if (report.diagnostics) return failed(report.diagnostics, snapshot, id)
      const result = protocol.verified(report, sources.proved(snapshot), id)
      const {confirmed, statement, work, review, target} = result
      const {span} = target.functions.find(fn => fn.name === id)
      return {functions: {[id]: {verdict: confirmed ? 'proved' : 'partial', sentence: statement, review, report,
        place: {file: target.file, span},
        facts: {work, reused: report.reused, replaySource: report.replaySource,
          included: result.scope.included, outside: result.scope.outside}}},
      problems: [], rows: rows(result), proof: result.proof, code: result.code}
    },

    // Null says that there is no telling. The proof failed, or Vox can't describe the rule.
    rule(result, id) {
      const {review, report} = result.functions[id]
      if (!report || report.unreviewed) return null
      if (!review) return
      const {promise, definitions} = review.contract
      return {digest: review.digest, title: promise, rows: ruleRows(review, report),
        contract: {promise, definitions: Object.keys(definitions).sort()}}
    },

    commands: tools => require('./commands').install({...tools, options: () => settings(tools.options())}),
    dispose: () => proofs.dispose()
  }
}

module.exports = {create}
