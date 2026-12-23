// The narration, as timeline.ts writes it and the other steps read it.
import fs from 'node:fs'

export interface Cue {n: number, at: string, stamp: string, t: number, end: number, spoken: string, shot: Shot}
export interface Chapter {no: string, short: string, title: string, tip: string, start: number, end: number, lines: Cue[]}
/** A piece of a take, such as repair:8.52-14.32, or several with their seconds. */
export type Shot=string | [number,string][]

export const readScript=(): Chapter[]=>JSON.parse(fs.readFileSync('edit/read.json','utf8'))
