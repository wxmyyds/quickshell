# Spotlight clipboard history

The optional clipboard watcher captures history for Spotlight. Installing Clavis alone does not
start it. The [installer](../installation.md#explicit-choices) lets the user enable it independently
of the Shell. `clavis-clipboard` owns capture, inspection and restoration. Cliphist owns stored bytes,
deduplication, history limits and deletion. There is no second Clavis clipboard database.

## Capture and restoration

- The backend accepts one representation per event. It prefers file lists, supported images and
  plain text over formatted text. Sensitive events are skipped. Clipboard offers can change between
  capture and a later MIME query; retaining a supported capture does not guarantee an atomic snapshot.
- `mimeAwareStore` and `mimeRestore` mean MIME-guided capture and semantic restoration, not an archive
  of the original offer. The protocol advertises `singleRepresentation: true`, `multiMime: false` and
  `originalMimePreserved: false`. Text normally returns as `text/plain;charset=utf-8`.
- The Shell validates the schema, command and result for `list`, `inspect`, `restore`, `delete` and
  `clear`. Act on stable entry IDs and discard obsolete responses. Restore uses the complete stored
  payload, never a summary, truncated preview or selected text.

## Layout and selection

The `spotlightClipboardStyle` preference selects `default` or `details`. Missing or invalid values use
Default. Both presentations share the same history and actions. Default restores on a single click.
Details selects on a single click, restores and closes on Enter, and restores without closing on
Shift+Enter. Its history and preview scroll independently and can stack without changing the preference.

Prioritize the selected entry. Only inspect entries still in history. Stop requesting previews when
they are no longer needed and refresh external file information when revisiting a reference.

## Preview boundaries

- **Text** is literal, including HTML, Markdown, XML and JSON. Do not interpret markup, decode entities
  or load embedded resources. `searchText` retains up to 262144 Unicode code points including whitespace.
  Indicate truncation. `characterCount` and `textLineCount` refer to the full text, including empty and
  trailing lines. CRLF counts as one separator. Do not invent statistics that are absent.
- **Images** use bounded, aspect-preserving previews. A static first frame does not change the original
  animation. Only supported local raster images are eligible for file previews. Do not load remote URLs,
  SVG, documents or embedded content. Report unsupported, corrupt or oversized images as unavailable.
- **Files** remain references, not archived copies. Metadata reflects inspection time. Top-level
  `byteSize` is the stored payload size; `files[].byteSize` with `sizeKnown` describes a referenced file.
  `modifiedTime` is in Unix seconds. Never infer a copy time or origin application, recursively size
  a directory, or hide a missing, unreadable or remote reference behind a generic icon.
