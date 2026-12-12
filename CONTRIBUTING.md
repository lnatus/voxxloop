# Contributing to voxxloop

Thanks for helping. voxxloop is a small app maintained by a small team, and it stays
useful by staying small: dictate, optionally clean up, insert. Contributions that make
that work better are very welcome. Contributions that make the app bigger usually are not.

Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Where help is most welcome

- **Bug reports**, especially text that lands in the wrong place, is lost, or is inserted
  twice. Use the bug report template; the app and macOS version matter.
- **App compatibility.** An app where insertion does not work, or where the mode should
  behave differently. Tell us the app and what happened.
- **Small fixes**: a bug, a crash, a wrong or unclear sentence, a missing German string.
- **Testing** on Macs and macOS versions we do not have, following
  [`app/docs/TESTING.md`](app/docs/TESTING.md).

## Before you write code

- **Small fix** (a few lines, obvious bug, typo): open a pull request directly.
- **Anything larger**, a new setting, a new mode, or a change in behaviour: open an issue
  first and wait for a maintainer to agree. We would rather say no to an idea than to
  finished work.

## Do

- Read [`app/SPEC.md`](app/SPEC.md) and [`app/CLAUDE.md`](app/CLAUDE.md) first. They hold
  the architecture and the rules the code follows.
- Keep one change per pull request.
- Run `make lint` and `make test` in `app/`. Both must pass.
- If you touch hotkeys, recording, the overlay or insertion, do the matching hand checks
  in `app/docs/TESTING.md` and say in the pull request which ones you did. These cannot
  be tested automatically.
- Put user-facing text into the string catalog, in English and German.
- Follow the code style already there: one type per file, typed errors per component,
  Swift 6 strict concurrency.

## Don't

- **No large features without an agreed issue.** They will be closed, however good they are.
- **No new dependencies.** The allowed set is WhisperKit, KeyboardShortcuts and Sparkle.
- **No telemetry, analytics or accounts.**
- **Never log transcripts, selected text, clipboard content or the API key.** Log states
  and timings only.
- **No code copied from other dictation apps.** Several are GPL-licensed and voxxloop is
  MIT. Reading them to understand an approach is fine.
- No hardcoded Claude model IDs outside the settings default.
- No reformatting or renaming of code you did not otherwise change.
- No pull requests for security problems: see [`SECURITY.md`](SECURITY.md).

## AI-assisted contributions

Fine with us, as long as you have read and understood every line you submit, ran the
tests, and did the hand checks yourself. Say in the pull request that you used a tool.

## License

By contributing you agree that your contribution is licensed under the MIT license of
this project.
