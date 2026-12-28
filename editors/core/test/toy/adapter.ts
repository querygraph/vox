'use strict'

// The smallest whole adapter. A line `name = body ; rule` is a function, and it is proved unless its body is `no`.
// The rule can't be read if the body is `no`, or if it is `lost`.
// The check says nothing about one whose body is `skip`.
import fs from 'node:fs'
import path from 'node:path'
import type {ExtensionContext} from 'vscode'
import {hash} from '../../text.ts'
import type {Adapter, Found, FunctionList, Options} from '../../types.ts'

interface Line {name: string, body: string, rule?: string, line: number}
interface Outline extends FunctionList {project?: string}
interface Judged extends Found {rule?: string | null}
/** What a tool saw, for the tests. */
export interface Seen {outlines: number, disposed: number, context?: ExtensionContext, options?: Options}

const lines = (text: string): Line[] => text.split('\n').flatMap((line, i) => {
  const match = /^(\w+) = (\w+)(?: ; (.+))?$/.exec(line)
  return match ? [{name: match[1], body: match[2], rule: match[3], line: i + 1}] : []
})

/** A tool of this kind for the files with one ending, and what it saw. Several can share an extension. */
export function tool(id: string, name: string, extension: string): {adapter: Adapter<Outline, Line[], Judged>, seen: Seen} {
  const seen: Seen = {outlines: 0, disposed: 0}, kept = id + '.project'
  const project = (folder: string) => fs.existsSync(path.join(folder, kept)) ? hash(fs.readFileSync(path.join(folder, kept))) : undefined
  const adapter: Adapter<Outline, Line[], Judged> = {
    id, name, extension,
    outline({file, text}) {
      seen.outlines++
      let at = 0
      const starts = text.split('\n').map(line => { const start = at; at += Buffer.byteLength(line) + 1; return start })
      return {proof: false, source: hash(text), project: project(path.dirname(file)), functions: lines(text).map(f => {
        const start = starts[f.line - 1]
        return {name: f.name, bytes: [start, start + f.name.length + 3 + f.body.length], nameBytes: [start, start + f.name.length]}
      })}
    },
    capture: ({file}) => ({directory: path.dirname(file), file: path.basename(file), names: [path.basename(file)], optional: [kept]}),
    affectsOutline: file => path.basename(file) === kept,
    agrees: (snapshot, outline) => (snapshot.files[kept] && hash(snapshot.files[kept])) === outline.project,
    check: async ({snapshot, options}) => {
      seen.options = options
      return lines(snapshot.files[snapshot.file].toString())
    },
    read: (found, {file}) => ({problems: [], rows: [], functions: Object.fromEntries(found.filter(f => f.body !== 'skip').map(f => [f.name,
      {verdict: f.body === 'no' ? 'open' : 'proved', sentence: f.body, place: {file, line: f.line}, rule: ['no', 'lost'].includes(f.body) ? null : f.rule, facts: {line: f.line}}]))}),
    rule(result, id) {
      const rule = result.functions[id]?.rule
      return rule ? {digest: hash(rule), title: rule, rows: [], contract: {rule}} : rule === null ? null : undefined
    },
    commands({context, register, reset}) {
      seen.context = context
      register('drop', () => reset('Dropped'))
    },
    async setup({options, progress}) {
      progress('Looking')
      if (options.loud) throw Error('Too loud.')
      return [{label: 'All there', icon: 'pass'}]
    },
    example: 'example' + extension,
    dispose() { seen.disposed++ }
  }
  return {adapter, seen}
}

export const {adapter, seen} = tool('toy', 'Toy', '.toy')
