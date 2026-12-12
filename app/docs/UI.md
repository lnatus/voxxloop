# Menu and settings: planned structure

What the menu bar menu and the settings window will contain once all milestones in
`SPEC.md` section 10 are done. Each item names the milestone that brings it.

Nothing appears before it works: no empty tabs, no disabled "coming soon" items. While
only one settings pane exists, the window shows it without a tab bar.

## Design rules

- Follow the macOS Human Interface Guidelines: a `Settings` scene laid out like System Settings, a sidebar of pages on the left and each page a grouped `Form` (`.formStyle(.grouped)`) on the right.
- The settings window carries the brand quietly: the title bar is transparent and the sidebar runs to the top edge, starting with the app icon, the name, the version and the speech model status. Pages have plain symbols; the selected page is filled in brand blue with white text, and all controls use brand blue as their accent.
- Labels are short nouns ("Shortcut", "Language"). Explanations go into a section footer, one sentence, secondary color.
- Every setting that sends data to the Anthropic API has its one-sentence privacy note directly below it (SPEC section 5 and 7).
- SF Symbols inside the menu. The menu bar icon is the voxxloop loop in brand blue: dimmed while the model loads, a progress ring while it downloads, pulsing with the voice while recording and breathing while transcribing. State shows there and in the glow along the bottom edge of the screen while a dictation runs.
- The brand name is always written lowercase: voxxloop.
- No confirmation dialogs except for deleting things (modes, history, a downloaded model).
- Opening Settings activates the app so the window comes to the front. Closing it hands focus back to the previously active app.

## Menu bar menu

```
Ready · Press ⌥Space to dictate              status, disabled         M1
Start Dictation                     ⌥Space                            M1
Write from Instruction              ⌥⇧Space   only while idle         M7
Insert Last Dictation               ⌃⌥V       disabled until one      M7
Mode                                     ▸   Automatic (Email) ✓       M4
                                             Raw, Default, Agents & IDEs,
                                             Message, Email
────────────────────────────────────────
Recent                                   ▸   last 5 dictations,       M4, only if
                                             click copies              any are kept
────────────────────────────────────────
⚠ Accessibility access is needed …           only while missing       M1
Allow Accessibility Access…                                           M1
────────────────────────────────────────
Settings…                               ⌘,                            M1
About voxxloop                              standard About panel     M1
Check for Updates…                          hidden until signed      M8
Quit voxxloop                          ⌘Q                            M1
```

While the speech model downloads or is optimised, the status line shows progress and
"Start Dictation" is hidden. The Mode submenu shows the mode that applies to the
frontmost app, and lets the user override it for the next dictation.

## Settings window

Every page has the same fixed size (`SettingsPage`, 680 × 560 points) under its title, so the
window does not change size when switching pages; longer pages scroll. The sidebar is 220 points wide.

| Page | Symbol | Sections and items | Milestone |
|---|---|---|---|
| General | `gearshape.fill` | **Dictation:** shortcut recorder (M1), Globe key (fn) on/off in addition to the shortcut, with hints for Input Monitoring and the macOS 🌐 key setting (M2). Write-from-instruction shortcut, default ⌥⇧Space, and Insert Last Dictation, default ⌃⌥V (M7). Sound at start and stop on/off (M7). Tap and hold both work for either key, so there is no push-to-talk switch. **Speech:** language Automatic / Deutsch / English (M4), microphone (M6). **Startup:** open at login (M4) | M1 |
| Modes | `rectangle.stack.fill` | List of modes on the left, detail on the right: name, apps (picker of installed apps), insert by pasting or typing, cleanup on/off, instructions, context use reference / instruction, writing model (M7), websites (M7) | M4, M5 |
| Vocabulary | `character.book.closed.fill` | **Hints:** one term per line, with a note that short lists work best. **Replacements:** two-column table, spoken form → written form | M4 |
| Claude | `text.badge.checkmark` | **Cleanup:** on/off with privacy note, API key (stored in the Keychain, shown masked, with a test button), model ID for cleanup and for writing (M7). **Context:** use selected text, always include the clipboard, each with its privacy note | M3, M5 |
| Speech Model | `waveform` | Four Whisper models (large-v3 turbo, its compressed version, small, base) with download size and a one-line trade-off; Download / Use / Delete, which one is in use, storage location with Show in Finder | M6 |
| History | `clock.arrow.circlepath` | Keep recent dictations on/off (off by default; off stops recording and keeps what is there), the kept dictations with date, mode and a copy button (with cleanup: what was spoken and the cleaned-up text), a search field, a period menu (any time, today, last 7 or 30 days, or a date range picked in a popover) and a filter (all, cleaned up, per mode), both of fixed width so the search field never moves; 100 at a time with Show More; Clear History | M4 |

Updates (automatic checks on/off) is in General, shown only in builds that can update (M8).

## Notes

Choosing a model in the Speech Model tab downloads it if needed and loads it in place of
the current one; only one model is kept in memory, and dictation waits while it loads.
The chosen model cannot be deleted.

There is no debug logging switch: the project rule is that transcript text
is never logged (CLAUDE.md), so there is nothing such a switch could turn on.
