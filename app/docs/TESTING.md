# Test matrix

Microphone, hotkeys, the overlay and insertion into other apps can only be checked by
hand. Run this matrix before tagging a milestone and after any change to hotkeys,
recording, context capture or insertion. M6 is done when every row is ✅.

Mark each row ✅ or ❌, and for ❌ write one line about what happened instead.

## Before you start

1. `make run`. Microphone, Accessibility and Input Monitoring are granted, the Globe key
   (fn) is on in Settings > General, the menu says Ready.
2. Cleanup is on with a working API key (Settings > Claude), Use selected text is on.
3. Copy the word `CLIPBOARD-CHECK` somewhere, so you can see whether the clipboard is
   restored.

"Dictate" below means: tap Fn, say one sentence, tap Fn.

## 1. Insertion

| # | App and place | Do | Expected | Result |
|---|---|---|---|---|
| 1.1 | Ghostty, Claude Code prompt, with an error pasted into it | Dictate | The spoken text appears after the pasted text, typed (not a "pasted text" placeholder), and nothing is submitted | |
| 1.2 | Ghostty, plain zsh prompt | Dictate two sentences | Typed on one line, nothing runs | |
| 1.3 | Rex, shell prompt | Dictate | As 1.2 | |
| 1.4 | Zed, editor | Dictate | Pasted at the cursor; ⌘V afterwards gives `CLIPBOARD-CHECK` | |
| 1.5 | Claude desktop, prompt field | Dictate | Pasted, not sent; clipboard restored | |
| 1.6 | Safari, any text field (e.g. a search box) | Dictate | Pasted; clipboard restored | |
| 1.7 | Chrome, a multi-line field (e.g. Gmail or GitHub comment) | Dictate | Pasted; clipboard restored | |
| 1.8 | Edge, a text field | Dictate | Pasted; clipboard restored | |
| 1.9 | Teams, chat message box | Dictate | Pasted as cleaned-up chat text, not sent | |
| 1.10 | WhatsApp, message box | Dictate | Pasted, not sent | |
| 1.11 | Outlook, new mail body | Dictate | Pasted as cleaned-up mail text | |
| 1.12 | Notes or TextEdit | Dictate right after a word, no space typed | A space is added before the text || 
| 1.13 | voxxloop's own Setup Guide, practice field | Dictate | Inserted | |

## 2. Edge cases

| # | Situation | Do | Expected | Result |
|---|---|---|---|---|
| 2.1 | Password field (e.g. a login page in Safari) | Click into it, dictate | Nothing typed into the field; the overlay says the text is on the clipboard | |
| 2.2 | Nothing focused | Click on the desktop, dictate | Overlay says the text is on the clipboard; no new file on the desktop; ⌘V in Notes gives it | |
| 2.3 | Read-only text (Outlook reading pane) | Click into the mail text, dictate | Text stays on the clipboard (not restored to `CLIPBOARD-CHECK`) | |
| 2.4 | Electron apps that read the clipboard late (Teams, WhatsApp) | Dictate 5 times quickly in a row | Every time the dictation is inserted, never `CLIPBOARD-CHECK` | |
| 2.5 | Hold to talk | Hold Fn, speak, release | Inserted on release | |
| 2.6 | ⌥Space | Tap ⌥Space, speak, tap ⌥Space | Inserted, no space character typed by the shortcut itself | |
| 2.7 | Cancel | Start, speak, press Esc | Nothing inserted, overlay disappears | |
| 2.8 | Fn after logging out and in | Log out and in (or restart), dictate with Fn without touching settings | Works on the first try | |
| 2.9 | Finder window | Click a file in a Finder window, dictate; then start renaming a file (Return) and dictate | First: no new file in the folder, text on the clipboard. Second: text goes into the name | |

App running as another user: no common app does this. Skip unless you have one.

Transcripts over 2,000 characters are pasted instead of typed in terminals, also on one
line. That takes about five minutes of speech, so the unit tests cover it.

## 3. Selected text (M5)

| # | Situation | Do | Expected | Result |
|---|---|---|---|---|
| 3.1 | Outlook, received mail, reply window open, quoted text selected | Dictate "sag, dass ich komme" | Selection stays; the reply is on the clipboard and the overlay says to click and press ⌘V | |
| 3.2 | Same, then click into the empty reply area | Dictate "sag, dass ich komme" | The reply is inserted at the cursor | |
| 3.3 | Your own draft selected | Dictate "schreib das kürzer und fass es zusammen" | The selection is replaced by the short version, with no intro sentence such as "Here is" | |
| 3.4 | Teams or WhatsApp, a message selected | Dictate "übersetze das ins Englische" | Replaced by the translation (the selection is read via ⌘C here) | |
| 3.5 | Ghostty, text selected | Dictate | Context is not used (Terminal mode); the text is typed at the prompt | |
| 3.6 | Any app, nothing selected | Dictate "antworte mit ja" | Cleaned up as dictated, never answered | |

## 4. Microphone

| # | Situation | Do | Expected | Result |
|---|---|---|---|---|
| 4.1 | Settings > General > Microphone | Choose a fixed microphone, dictate | Recorded from that microphone (speak into it, the overlay level moves) | |
| 4.2 | During a recording | Connect AirPods (or plug in a USB mic) while speaking, keep speaking, stop | The recording goes on; everything said, before and after, is inserted | |
| 4.3 | During a recording | Disconnect the device in use while speaking, stop | The recording goes on with the next device; the text is inserted | |
| 4.4 | The fixed microphone from 4.1 is disconnected | Dictate | Settings show it as "(not connected)"; recording uses the system default | |
| 4.5 | After 4.2 or 4.3 | Dictate again | Works normally | |

## 5. Speech model

| # | Do | Expected | Result |
|---|---|---|---|
| 5.1 | Settings > Speech Model, Download next to Whisper base | Progress in the row and the menu; then In Use; dictation works | |
| 5.2 | Use next to a downloaded model that was never used | No download; the row says it is being optimized for this Mac (a few minutes the first time), then In Use | |
| 5.3 | Delete next to Whisper base | Row shows Download again; the folder is gone (Show in Finder) | |
| 5.4 | Quit and relaunch | The model chosen last is used | |

## 6. Writing, websites, insert again, sounds (M7)

| # | Situation | Do | Expected | Result |
|---|---|---|---|---|
| 6.1 | Mail, new message, cursor in the body | ⌥⇧Space, say "schreib Anna, dass ich Donnerstag komme", ⌥⇧Space | The overlay says Write; a finished short email is inserted, not the instruction | |
| 6.2 | Claude cleanup off (Settings > Claude) | ⌥⇧Space | Nothing is recorded; the overlay says that writing needs Claude | |
| 6.3 | Mail, a received mail selected, cursor in the reply | ⌥⇧Space, "antworte, dass ich zusage" | A reply to the selected mail is written | |
| 6.4 | Settings > Modes > Email, Model for writing set to a larger model | Repeat 6.1 | Works; noticeably slower is fine, more than 15 seconds is a problem | |
| 6.5 | Chrome on claude.ai, cursor in the prompt | Dictate with Fn | The overlay shows Agents & IDEs (not Default) | |
| 6.6 | Safari on outlook.office.com, new mail | Dictate | The overlay shows Email | |
| 6.7 | Chrome on another site, e.g. github.com | Dictate | The overlay shows the browser's own mode (Default) | |
| 6.8 | Settings > Modes > Message, add `github.com` | Repeat 6.7 | The overlay shows Message | |
| 6.9 | After any dictation, click into another text field | ⌃⌥V (or menu > Insert Last Dictation) | The same text is inserted again | |
| 6.10 | Right after launch, nothing dictated yet | Open the menu | Insert Last Dictation is greyed out | |
| 6.11 | Any app | Start and stop a dictation; then start one and press Escape | A quiet sound at start and at stop; no stop sound on Escape | |
| 6.12 | Settings > General, turn Sound at start and stop off | Dictate | No sounds | |
| 6.13 | Any app | Hold Fn about half a second, release, speak, tap Fn | No "No speech was recognized"; recording goes on after the release and the text is inserted | |
| 6.14 | Any app | Hold Fn for two seconds while speaking, release | Push-to-talk still works: released means inserted | |
| 6.15 | Any app, sounds on | Tap Fn and start speaking right at the sound | The first words are in the text | |
| 6.16 | Settings | Click through all pages | The window keeps its size; long pages scroll | |
| 6.17 | Settings > Modes > Agents & IDEs | Look at the apps | VS Code and Cursor show a generic icon and "Not installed" when missing; no bundle IDs | |
| 6.18 | Settings > History, Keep recent dictations on | Dictate twice, open the History tab | Both dictations listed, newest first, with date; copy button puts the text on the clipboard | |
| 6.19 | Settings > History | Turn Keep recent dictations off, dictate, quit and reopen | The earlier dictations are still listed, the new one is not; Clear History empties the list | |
| 6.20 | Settings > History, Keep recent dictations on, an API key set | Dictate once in a mode with cleanup (Email) and once in Terminal, open the History tab | The Email entry shows Spoken and Cleaned Up, the Terminal entry only the text; both show their mode | |
| 6.21 | Settings > History with several entries | Type a word from a spoken text into Search, then pick Cleaned Up and a mode in the filter, then Today and a Date Range that excludes today | Only matching entries are listed; a search with no match says No matching dictations | |
| 6.22 | History kept by 0.9.0 before this change (history.json) | Start the new version, open the History tab | The earlier entries are listed; Application Support/voxxloop has history.jsonl and no history.json | |
| 6.23 | Settings window, light and dark | Open Settings, click through every page in the sidebar, then History > period menu > Date Range… | The sidebar shows the icon, version and model status, the selected page in blue; the window keeps its size; the date range opens in a popover and the search field and the list do not move | |

## 7. Speed

Dictate about ten times, a few of them ten seconds long, some with cleanup and one reply
from selected text. Then run `make timings` and paste the table here. Each median should
be within its target (SPEC.md section 9).

```
(paste the output of make timings)
```
