# Security

voxxloop reads the microphone, inserts text into other apps, can read selected text and
the clipboard, and keeps an Anthropic API key. If you find a way to misuse any of that,
please tell us privately first.

## Reporting a vulnerability

Use **[Report a vulnerability](https://github.com/baseloop-gmbh/voxxloop/security/advisories/new)**
on the Security tab of this repository. Only the maintainers see the report.

Please do not open a public issue, pull request or discussion for a security problem.

Include what you can of:

- the voxxloop version (About voxxloop) and the macOS version
- what an attacker can do, and what they need for it (local access, a malicious app,
  a crafted web page, a network position)
- steps to reproduce

We confirm the report within a week, keep you updated while we fix it, and credit you
in the release notes unless you prefer not to be named.

## Supported versions

Only the latest release gets security fixes. The app updates itself, so a fix reaches
users through a normal release.

## In scope

- The API key leaving the Keychain, or being sent anywhere but the Anthropic API
- Transcripts, selected text or clipboard content written to logs, disk or the network
  in ways [the README](README.md#privacy) does not describe
- Text inserted somewhere the user did not intend, for example into another app, or a
  command run in a terminal without the user pressing Return
- The update feed: installing an update that is not signed with the voxxloop key
- Anything that lets another app or a web page use voxxloop's Accessibility or
  microphone access

## Out of scope

- Problems that need an attacker who already controls the user account
- What the Anthropic API does with text after it receives it: see Anthropic's own terms
- Missing hardening without a concrete attack
