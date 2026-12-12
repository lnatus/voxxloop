# Releasing voxxloop

`make release VERSION=x.y.z` builds a signed and notarized DMG, the Sparkle appcast and
the Homebrew cask in `build/release/`. It publishes nothing. The commands to publish are
printed at the end.

## One-time setup on the release Mac

All of this stays on the Mac. Nothing below goes into the repository.

### 1. Developer ID certificate

Needs the Apple Developer Program membership of baseloop GmbH.

1. Xcode > Settings > Accounts: add the Apple Account that is in the baseloop GmbH team.
2. Select the team, Manage Certificates…, + > **Developer ID Application**.
3. Check: `security find-identity -v -p codesigning` lists
   `Developer ID Application: baseloop GmbH (TEAMID)`.
4. Put the team ID into `app/Local.mk`:

   ```
   RELEASE_TEAM_ID := TEAMID
   ```

Changing the team later resets every user's Microphone and Accessibility grants and makes
the saved API key unreadable, so the first public release must already use this team.

### 2. Notarization credentials

Create an app-specific password at account.apple.com (Sign-In and Security > App-Specific
Passwords), then:

```
xcrun notarytool store-credentials voxxloop-notary --apple-id <apple-account> --team-id TEAMID
```

It asks for the password and keeps it in the Keychain.

### 3. Sparkle signing key

Once, and only once. A second key would lock every installed copy out of updates.

```
app/build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
```

It keeps the private key in the login Keychain and prints the public key. Put the public
key into `app/project.yml` as `SPARKLE_PUBLIC_KEY` and commit it; that turns the updater
on. Back up the private key somewhere safe outside the repository:

```
generate_keys -x voxxloop-sparkle-private-key   # store in the password manager, then delete the file
```

### 4. Homebrew tap

Create the public repository `baseloop-gmbh/homebrew-tap` with a `Casks/` folder. Users then
install with `brew install baseloop-gmbh/tap/voxxloop`.

## Every release

1. Commit everything; the build number is the commit count, so it always grows.
2. Optional: release notes for the update dialog as Markdown in
   `app/build/release/updates/voxxloop-x.y.z.md`. They are embedded in the appcast.
3. `make release VERSION=x.y.z` (takes a few minutes, mostly notarization).
4. Install the DMG from `app/build/release/x.y.z/` on the Mac and run the key scenario.
5. Run the printed commands: tag, GitHub release with the three DMGs and `appcast.xml`,
   cask into the tap.

The appcast is read from `releases/latest/download/appcast.xml`. Every release must carry
it and be the latest release on GitHub.

## Download numbers

Every release carries the same DMG under three names, one per way in, so that GitHub's
download counts tell them apart without any tracking in the app or on the website:

| File | Downloaded by | Counts |
|---|---|---|
| `voxxloop.dmg` | the website's download button (`releases/latest/download/voxxloop.dmg`) | new downloads from the website |
| `voxxloop-x.y.z.dmg` | the Homebrew cask | installs and upgrades through Homebrew |
| `voxxloop-x.y.z-update.dmg` | Sparkle, through the appcast | updates installed from the app |
| `appcast.xml` | every running copy, about once a day | update checks: roughly how many copies are in use |

The counts are totals per file and release, without dates:

```
gh api repos/baseloop-gmbh/voxxloop/releases --jq '.[] | {tag: .tag_name, assets: [.assets[] | {name, download_count}]}'
```

A count is of downloads, not people: one person can download twice, and a Mac that is off
does not check for updates.

Versions below 1.0 are betas, starting with 0.9.0. The release title says "(Beta)", but
never tick "Set as a pre-release" on GitHub: `releases/latest` skips pre-releases, so the
update check and the website's download link would miss the new version.

## When something fails

- **No Developer ID certificate**: step 1. Debug builds sign with Apple Development and
  are not affected.
- **Notarization not accepted**: `xcrun notarytool log <id> --keychain-profile voxxloop-notary`
  shows which file failed and why.
- **No Sparkle key**: step 3. Never generate a new key if one was used for a release
  before; import the backup with `generate_keys -f <file>`.
