/**
 * dsh-codex-windows-hide
 *
 * On Windows, `child_process.spawn()` without `windowsHide: true` allocates a
 * visible console window for the child. DSH's Codex subagent spawns
 * `codex app-server --stdio` per run, so every Codex call flashes a black
 * console box. This plugin monkey-patches `spawn`/`spawnSync` to force
 * `windowsHide: true` for the configured command keywords.
 *
 * The patch is applied at plugin setup (very early in the profile load, before
 * the subagent service spawns anything) and is a no-op on non-Windows hosts.
 *
 * @module dsh-codex-windows-hide
 */

import { spawn, spawnSync } from 'node:child_process'

/** Configuration surface exposed in DSH Settings → Plugins. */
export interface Config {
  /**
   * Apply the patch at all. Turning this off leaves `child_process` untouched
   * and is equivalent to not having the plugin installed.
   * @default true
   */
  enabled?: boolean
  /**
   * Only commands whose string form contains one of these keywords (case
   * insensitive) get `windowsHide: true`. A command is matched against
   * `command + ' ' + args.join(' ')`.
   * @default ['codex']
   */
  targetCommands?: string[]
}

export const name = 'dsh-codex-windows-hide'

interface ResolvedConfig {
  enabled: boolean
  targetCommands: string[]
}

const DEFAULTS: ResolvedConfig = {
  enabled: true,
  targetCommands: ['codex'],
}

let applied = false

/**
 * Decide whether a spawn call should receive `windowsHide: true`.
 * @param targetCommands configured keywords, already lower-cased.
 * @param command spawn command (string or argv element).
 * @param args spawn argument list.
 * @returns true when the call matches any configured keyword.
 */
function matches(
  targetCommands: readonly string[],
  command: unknown,
  args: unknown,
): boolean {
  const cmd = typeof command === 'string' ? command : ''
  const argv = Array.isArray(args) ? args.filter((a) => typeof a === 'string') : []
  const haystack = `${cmd} ${argv.join(' ')}`.toLowerCase()
  return targetCommands.some((kw) => haystack.includes(kw))
}

/**
 * Patch the `node:child_process` module exports in place.
 *
 * The module namespace is a singleton in Node, so overwriting its `spawn` and
 * `spawnSync` properties affects every later caller, including modules that
 * were already imported (they hold a reference to the same property read at
 * call time only for destructured bindings; those that destructured before the
 * patch keep working unchanged, which is the safe direction).
 *
 * @param targetCommands keywords to match, lower-cased by this function.
 */
function applySpawnPatch(targetCommands: readonly string[]): void {
  if (process.platform !== 'win32') return
  if (applied) return

  const keywords = targetCommands.map((kw) => kw.toLowerCase()).filter(Boolean)
  if (keywords.length === 0) return

  // `spawn` / `spawnSync` are typed as overloaded functions; the wrapper keeps
  // the overload set by delegating to the original reference.
  const originalSpawn = spawn
  const originalSpawnSync = spawnSync

  const patchedSpawn = function patchedSpawn(this: unknown, ...call: any[]): any {
    const [command, args, options] = call
    if (matches(keywords, command, args)) {
      // Options may be omitted entirely; supply one so windowsHide lands.
      const next = options === undefined || options === null ? {} : { ...options }
      next.windowsHide = true
      return (originalSpawn as any).call(this, command, args ?? [], next)
    }
    return (originalSpawn as any).apply(this, call)
  }

  const patchedSpawnSync = function patchedSpawnSync(this: unknown, ...call: any[]): any {
    const [command, args, options] = call
    if (matches(keywords, command, args)) {
      const next = options === undefined || options === null ? {} : { ...options }
      next.windowsHide = true
      return (originalSpawnSync as any).call(this, command, args ?? [], next)
    }
    return (originalSpawnSync as any).apply(this, call)
  }

  // `import { spawn } from 'node:child_process'` resolves to the same object we
  // mutate here, so already-imported modules see the patch.
  const childProcess = require('node:child_process') as typeof import('node:child_process')
  childProcess.spawn = patchedSpawn as typeof childProcess.spawn
  childProcess.spawnSync = patchedSpawnSync as typeof childProcess.spawnSync

  applied = true
  // eslint-disable-next-line no-console
  console.log(
    `[dsh-codex-windows-hide] windowsHide patched for: ${keywords.join(', ')}`,
  )
}

/**
 * Cordis plugin setup. DSH calls this once at profile start with the resolved
 * configuration from Settings → Plugins.
 * @param _ctx Cordis context (unused: the patch is global and idempotent).
 * @param config resolved plugin configuration.
 */
export function apply(_ctx: unknown, config: Config = {}): void {
  const resolved: ResolvedConfig = {
    enabled: config.enabled ?? DEFAULTS.enabled,
    targetCommands: config.targetCommands ?? DEFAULTS.targetCommands,
  }

  if (!resolved.enabled) {
    // eslint-disable-next-line no-console
    console.log('[dsh-codex-windows-hide] disabled by configuration; no patch applied')
    return
  }

  if (process.platform !== 'win32') {
    // eslint-disable-next-line no-console
    console.log('[dsh-codex-windows-hide] not Windows; no patch applied')
    return
  }

  applySpawnPatch(resolved.targetCommands)
}

export default { name, apply }