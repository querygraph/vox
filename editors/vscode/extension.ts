import type {ExtensionContext} from 'vscode'
import {adapter} from './adapter.ts'
import {install} from './core/editor.ts'
import type {FileCheck, Judged, Outline, Refused} from './report.ts'

export const activate = (context: ExtensionContext) => install<Outline, FileCheck | Refused, Judged>(context, adapter)
