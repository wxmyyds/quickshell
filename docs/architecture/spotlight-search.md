# Spotlight search

[IPC, shortcuts and commands](../ipc.md#spotlight) describe how to enter each mode. Search opens
with an empty input and no results. It searches the loaded apps, static settings and actions,
and known wallpapers, in that order. It does not combine unrelated category scores, read clipboard
history, scan directories or issue web queries. Files and Web are explicit actions that receive the
original query. The wallpaper list changes on startup, directory changes or an explicit refresh.

## Selection and navigation

- Group headings are not selectable. Apps and wallpapers each occupy one responsive row. Settings
  and actions each show up to two matches. Up/Down moves between rows and Left/Right within a tile row.
  Preserve the selected result by identity across reflow, not by its old visual position.
- A result from an earlier query must not activate. Only explicit activation can execute an action;
  repeated Enter events must not repeat it. Let the input method handle keys while composing text.
- Escape dismisses the active modal or mode rail before clearing ordinary input or closing Spotlight.
  Returning from a tool restores the previous query, selection and temporary presentation choices.
  Tools opened from the command palette return there first. Changing modes explicitly or closing
  clears transient state, not saved preferences.
- Release exclusive input before handing focus to another window. When navigating to Settings, the
  newest request wins. Manual navigation or closing cancels the pending request. Highlight the
  requested section only when available; report missing or hidden content instead of navigating
  elsewhere. Map edits remain local until saved; automatic location is an explicit reset action.

## Files and privacy

Files searches the user's home directory using literal, case-insensitive queries. A slash in the
query matches paths. Respect normal ignore and hidden-file rules and do not follow directory
symlinks. Empty input must not enumerate the home directory. Bound the work and result set,
indicate limited searches and discard obsolete results when the query or mode changes.

Open uses the system association and blocks executable content. Reveal requests selection through
FileManager1; opening the parent directory instead does not guarantee selection. Failures keep
Spotlight open. [Clipboard history](clipboard.md) is a separate data source. Inactive modes must
not start new searches or inspections. Application ranking follows the same
[usage policy](config-isolation.md#spotlight-应用排序与使用记录) in both Search and Apps.

## Declarative catalogs

- [Settings routes](../../Common/settings-routes.json) declare stable IDs, translated titles,
  aliases, icons and navigation paths. [Settings navigation](../../Modules/ControlCenter/SettingsNavigation.js)
  determines category order and membership. Moving a page must not invalidate its public ID.
  Dynamic devices, settings values and user content do not belong in this catalog.
- A `SettingsSearchAnchor` declares a real section with a single-line JSON literal: `id`, `route`,
  `title`, `context`, `icon`, `aliases` and optionally an allowed `availability` condition. The section
  owns its target and uses the declared title. Never infer entries from arbitrary UI text.
- [Shortcut declarations](../../scripts/system/niri-actions.json) classify actions as `include`,
  `alias`, `settings`, `parameters`, `internal` or `unsafe`. Only explicitly allowed actions with
  validated, fixed arguments are executable. Recheck availability and retain confirmations.
  Never evaluate query text, shell expressions or parameter templates as commands.
- Keep the generated catalog in sync through the [generator](../../scripts/dev/generate-search-catalog.py),
  not manual edits. The [translation target](../internationalization.md#updating-catalogs) also regenerates
  it. Catalog lookup must not instantiate settings pages, read user configuration or execute actions.
