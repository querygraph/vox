import type {ExtensionContext} from 'vscode'
import {create} from './adapter.ts'
import {commands} from './commands.ts'
import {install} from './core/editor.ts'
import type {FileCheck, Judged, Outline, Refused} from './report.ts'

export const activate = (context: ExtensionContext) => 
  install<Outline, FileCheck | Refused, Judged>(context, {...create(), commands})
