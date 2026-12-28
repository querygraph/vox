interface Command {command: string, title: string, category?: string, icon?: string, enablement?: string}
type Menus = Record<string, {command: string, when?: string, group?: string}[]>
/** A group of settings in package.json. */
export interface Section {title: string, properties: Record<string, unknown>}

const FURTHER = {
  verifyFile: 'Verify Every Function in This File',
  checkSetup: 'Check Setup',
  openExample: 'Open an Example'
}

/** What one tool adds to an extension. */
export interface Tool {
  id: string
  name: string
  extension: string
  files?: string[]
  commands?: Command[]
  menus?: Menus
  settings?: Record<string, unknown>
  /** Those of the core's further commands that the adapter has what it takes for. */
  offers?: (keyof typeof FURTHER)[]
}

/** What an extension says of itself. The rest of it goes into package.json as it is. */
export interface Whole {
  id: string
  name: string
  version?: string
  publisher?: string
  displayName?: string
  description?: string
  [more: string]: unknown
}

/** A tool's manifest.json. It is the tool, and also an extension that has only that tool. */
export type Own = Whole & Tool

/** The names of an extension's settings. `configuration` is that part of its package.json, which is one group or several. */
export const settingKeys = (configuration: Section | Section[]): string[] => [configuration].flat().flatMap(section => Object.keys(section.properties))

/** Those of an extension's settings that are one tool's, each with its name without the tool's prefix. An extension can hold several tools. */
export const settingsOf = (id: string, keys: string[]): [key: string, name: string][] =>
  keys.filter(key => key.startsWith(id + '.')).map(key => [key, key.slice(id.length + 1)])

// A tool's own menu items come after the core's, and may be in places where the core has none.
const joined = (own: Menus, core: Menus): Menus => Object.fromEntries([...new Set([...Object.keys(core), ...Object.keys(own)])]
  .map(place => [place, [...(core[place] || []), ...(own[place] || [])]]))

// What one tool brings. All of it is under the tool's id, so that no tool can take what is another's.
function brought({id, name, extension, commands = [], menus = {}, settings = {}, offers = []}: Tool) {
  const stray = [...commands.map(each => each.command), ...Object.keys(settings)].find(key => !key.startsWith(id + '.'))
  if (stray) throw Error(`${name} names \`${stray}\`, which doesn't begin with \`${id}.\`.`)
  const command = (key: string, title: string, icon?: string, enablement?: string): Command => ({command: id + '.' + key, title, category: name,
    ...(icon ? {icon: '$(' + icon + ')'} : {}), ...(enablement ? {enablement: id + '.' + enablement} : {})})
  const here = 'resourceScheme == file && resourceExtname == ' + extension + ' && isWorkspaceTrusted'
  const view = 'view == ' + id + '.results && ' + id + '.'
  const section: Section = {title: name, properties: {
    [id + '.executable']: {type: 'string', scope: 'machine', default: '',
      description: 'Absolute path to a ' + id + ' executable. Leave empty to use the one in this extension.'},
    [id + '.codeLens']: {type: 'boolean', default: true,
      description: 'Show Verify links above functions. No proof starts until you ask for one.'},
    ...settings}}
  return {
    commands: [
      command('verifyFunction', 'Verify Function', 'verified'),
      command('selectFunction', 'Select Function to Verify…', 'list-selection'),
      command('showResults', 'Show Verification Results'),
      command('showOutput', 'Show Details'),
      command('approveRule', 'Approve the Rule', 'thumbsup', 'canApprove'),
      command('forgetRule', 'Forget the Approved Rule', 'trash', 'hasRule'),
      command('exportApprovals', 'Export Approved Rules…', 'export', 'hasRule'),
      command('importApprovals', 'Import Approved Rules…', undefined, 'hasResult'),
      command('cancel', 'Cancel Verification', 'debug-stop', 'running'),
      ...offers.map(key => command(key, FURTHER[key])),
      ...commands],
    menus: joined(menus, {
      'editor/title': [{command: id + '.verifyFunction', when: here, group: 'navigation@55'}],
      'editor/context': [
        {command: id + '.verifyFunction', when: here, group: '1_modification@1'},
        {command: id + '.selectFunction', when: here, group: '1_modification@2'},
        ...(offers.includes('verifyFile') ? [{command: id + '.verifyFile', when: here, group: '1_modification@3'}] : [])],
      'view/title': [
        {command: id + '.cancel', when: view + 'running', group: 'navigation'},
        {command: id + '.approveRule', when: view + 'canApprove', group: 'navigation@1'}]
    }),
    view: {id: id + '.results', name, when: id + '.active', visibility: 'visible'},
    section
  }
}

// The parts of package.json that every extension on this core has.
function packed<C>(whole: Whole, tools: Tool[], files: string[], configured: (sections: Section[]) => C) {
  const {id, name, ...rest} = whole
  // What is a tool's is not the extension's.
  for (const key of ['extension', 'files', 'commands', 'menus', 'settings', 'offers']) delete rest[key]
  const twice = tools.find((tool, i) => tools.findIndex(other => other.id === tool.id) < i)
  if (twice) throw Error(`Two tools have the id \`${twice.id}\`.`)
  const parts = tools.map(brought)
  const places = [...new Set(parts.flatMap(part => Object.keys(part.menus)))]
  const menus: Menus = Object.fromEntries(places.map(place => [place, parts.flatMap(part => part.menus[place] || [])]))
  return {
    ...rest,
    name: id,
    engines: {vscode: '^1.93.0'},
    categories: ['Programming Languages', 'Testing'],
    extensionKind: ['workspace'],
    activationEvents: ['onStartupFinished'],
    main: './extension.js',
    capabilities: {untrustedWorkspaces: {supported: false, description: name + ' runs local compilers and proof tools.'}, virtualWorkspaces: {supported: false}},
    contributes: {
      commands: parts.flatMap(part => part.commands),
      menus,
      views: {explorer: parts.map(part => part.view)},
      configuration: configured(parts.map(part => part.section))
    },
    files
  }
}

/** The package.json of an extension that has one tool. `own` is that tool's manifest.json. */
export function manifest(own: Own): ReturnType<typeof packed<Section>>
/**
 * The package.json of an extension that has several tools. Each tool has its commands, its view and its settings
 * under its own id, and its files are in a folder that has its id for a name.
 */
export function manifest(whole: Whole, tools: Tool[]): ReturnType<typeof packed<Section[]>>
export function manifest(whole: Whole, tools?: Tool[]) {
  if (tools) return packed(whole, tools, ['extension.js', 'core', ...tools.map(tool => tool.id), 'README.md'], sections => sections)
  const own = whole as Own
  return packed(own, [own], ['extension.js', 'adapter.js', 'core', ...(own.files || []), 'README.md'], sections => sections[0])
}
