# Internationalization

Clavis uses English source text with Qt's context-based translation system.
English (`en_US`), Simplified Chinese (`zh_CN`), and Traditional Chinese (`zh_TW`)
are maintained together in `i18n/clavis_*.ts`.

## Language selection

A saved language selection takes precedence. Without one, Clavis selects the
first supported language in Qt's system UI language preferences, falling back
to English if none match. English variants use `en_US`; Chinese defaults to
`zh_CN`, while Hant and Taiwan/Hong Kong/Macao locales use `zh_TW`. An explicit
Hans script selects Simplified Chinese even with a Traditional Chinese region.

Language normalization lives in `Clavis.I18n.I18nManager`; UI preferences use
that same resolver. Existing saved choices remain valid. Switching UI language
does not change the global regional locale, temperature units, weather location,
or clock preferences. Language labels remain English, 简体中文, and 繁體中文.

## Editing messages

- Write concise English inside `qsTr()` / `qsTranslate()`. Preserve context and
  disambiguation when moving or changing a message.
- Update both Chinese translations with each source change. Retain the English
  catalog: the runtime loads it too, including English plural forms.
- Use `%1`, `%2`, etc. with `.arg()` for dynamic values. Translate complete
  phrases, not word fragments joined around a variable. Use Qt numerus messages
  for counts (`qsTr("%n minute(s) ago", "", count)`).
- Keep labels brief. Do not repeat a title in supporting text or describe a
  switch's visible state. Keep error reasons and destructive-action warnings.
- Leave configuration keys, protocol values, user data, names, Chinese comments,
  and language-specific date formatting alone. They are not translation sources.
- Missing translations fall back to English source text. Review unfinished
  entries before shipping; extraction cannot translate new messages for you.

Use consistent terms: **Settings**, **Quick settings**, **Sidebar**, **Desktop
cards**, **Keystone**, **Clipboard**, **Cloud storage**, **Connect**,
**Disconnect**, **Cancel**, **Delete**, and **Reset**. Use *Delete* for removal of
saved data, and *Remove* when only taking an item out of a layout or selection.

## Updating catalogs

In a GitHub Actions build environment, after CMake configuration, extract source messages with:

```bash
cmake --build build --target update_translations
```

The translation target includes the Shell and its i18n module, not tests or third-party headers.
It also refreshes the [search catalog](architecture/spotlight-search.md#declarative-catalogs).
Review the resulting TS files, including all changed messages, contexts, placeholders and plurals.
Local checks may parse XML; compilation and automated tests run only in Actions.

Verify language changes, English fallback, regional settings, long labels and Chinese rendering.
Character scanning does not establish that visible messages are correctly translated.
