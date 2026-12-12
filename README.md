# voxxloop

Local dictation for macOS with per-app cleanup by Claude.

Hold a key, speak, release. The text appears where your cursor is. Speech is
transcribed on your Mac. If you add an Anthropic API key, Claude tidies up the
transcript to fit the app you are in: a clear instruction in the terminal, a short
message in Teams, a proper email in Outlook.

Website: [voxxloop.com](https://voxxloop.com) · auf Deutsch: [voxxloop.de](https://voxxloop.de)

> Status: beta. The first release, 0.9.0, is being signed and notarized. Until then,
> build it from source as described below. See [`app/SPEC.md`](app/SPEC.md) for the plan.

## Why another dictation app

- **Open source and free.** MIT-licensed, no account, no subscription.
- **Audio stays on your Mac.** Only the transcribed text goes to the API, and only if you turn cleanup on.
- **Built for working with AI agents.** Dictated prompts keep file paths, identifiers and technical terms intact.
- **German, English and both mixed.**

## Requirements

- Apple Silicon Mac, macOS 14 or later
- About 1.6 GB of disk for the default speech model, downloaded on first start
- Optional: an Anthropic API key for cleanup (billed by Anthropic per use)

While idle, voxxloop uses about 90 MB of memory (Activity Monitor, default speech model
loaded).

## Install

Once the first release is out:

```
brew install baseloop-gmbh/tap/voxxloop
```

Or download the DMG from [Releases](https://github.com/baseloop-gmbh/voxxloop/releases), open it
and drag voxxloop to Applications. The app is signed and notarized and updates itself.

On first start voxxloop asks for the microphone and for Accessibility (to insert text into
other apps) and downloads the speech model. Tap Fn to start and stop a dictation.

## Building from source

```
brew install xcodegen
cd app
make build
make test
make run
```

Releases are built with `make release`, see [`app/docs/RELEASING.md`](app/docs/RELEASING.md).

## Privacy

Audio is processed in memory and never stored or uploaded. With cleanup enabled,
the transcript text is sent to the Anthropic API. There is no telemetry.

## Contributing

Bug reports, app compatibility reports and small fixes are very welcome. Please open an
issue before working on anything larger. See [`CONTRIBUTING.md`](CONTRIBUTING.md).

Security problems: please report them privately, see [`SECURITY.md`](SECURITY.md).

## License

MIT. See `LICENSE`.

Built by [baseloop](https://baseloop.de).
