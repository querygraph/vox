// All of Vox for an editor: what the shared core needs, and Vox's own commands. An extension with
// several tools takes this too.
import {commands} from './commands.ts'
import {create} from './language.ts'

export const adapter = {...create(), commands}
