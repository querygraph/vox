// Three tools in one extension. The one in the middle can't start. A fourth sees the extension as people have it, and not as a test runs it.
import {ExtensionMode} from 'vscode'
import type {ExtensionContext} from 'vscode'
import {installAll} from '../../editor.ts'
import {tool} from '../toy/adapter.ts'

export const toy = tool('toy', 'Toy', '.toy'), tin = tool('tin', 'Tin', '.tin'), out = tool('out', 'Out', '.out')
const bad = {...tool('bad', 'Bad', '.bad').adapter, commands() { throw Error('Bad has nothing to start with.') }}

// VS Code's own object can't be changed, so a plain one stands in front of it.
const shipped = (context: ExtensionContext) => new Proxy({} as ExtensionContext, {
  get: (_, key) => key === 'extensionMode' ? ExtensionMode.Production : Reflect.get(context, key, context),
  has: (_, key) => key in context
})

export const activate = async (context: ExtensionContext) =>
  ({failed: [...await installAll(context, [toy.adapter, bad, tin.adapter]), ...await installAll(shipped(context), [out.adapter])]})
