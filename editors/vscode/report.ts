// What `vox check --json`, `vox functions` and `vox editor` print. vox/report writes the first.
import type {Found, FunctionList, Position} from './core/types.ts'

export type Span = [Position, Position]

export interface Outline extends FunctionList {
  format: 'vox-functions-1'
  /** The libraries that the project file names for this module, and the digest of that file. */
  using?: string[]
  manifest?: string
}

export interface Claim {kind: string, claim: string}

export interface CheckedFunction {
  name: string
  span: Span
  claims: Claim[]
  public?: boolean
  promise?: string | null
  outside?: boolean
}

export interface Unit {unit: string, file: string, role?: 'client' | 'provider', functions: CheckedFunction[]}

export type RuleKind = 'requires' | 'ensures' | 'ensures_each' | 'same_as' | 'first' | 'invariant' | 'test'
export type Rules = Partial<Record<RuleKind, {name: string, span: Span, file?: string}>>

/** Which functions of a module the proof is about. */
export interface Scope {
  request: string
  roots: {name: string}[]
  included: string[]
  outside: {name?: string | null, kind?: string, span: Span}[]
  exports?: {name: string, included: boolean, span: Span}[]
}

export interface Evidence {
  kernels: string[]
  axioms: string[]
  claims: string[]
  directory: string
  sources: Record<string, string>
  selections?: Record<string, Scope>
  contracts?: Record<string, Rules>
  dependency?: {contracts?: Record<string, Rules>}
  callbacks?: unknown
  parallel?: unknown
  wraps?: unknown[]
  code?: string
  modules?: Record<string, string>
}

/** The rule of one function, with everything that it refers to. */
export interface Review {
  digest: string
  contract: {function: string, promise: string, definitions: Record<string, unknown>, types: Record<string, unknown>}
}

export interface FileCheck {
  format: 'vox-file-check-1'
  proof: true
  key?: string
  reused?: boolean
  /** The build whose kernel run this one shares. */
  replaySource?: string
  evidence: Evidence
  files: Unit[]
  libraries?: {files: Unit[]}[]
  reviews?: Review[]
  /** Why Vox could not describe the rule. */
  unreviewed?: string
}

export interface Diagnostic {code: string, message: string, path: string, span?: Span | null}
export interface Refused {diagnostics: Diagnostic[]}
/** An error from Vox, with its problems if it named any. */
export type VoxError = Error & {code?: string, diagnostics?: Diagnostic[]}

/** A function in the editor, with what a person can approve and the proof that they can open. */
export interface Judged extends Found {review?: Review, report?: FileCheck, code?: string}
