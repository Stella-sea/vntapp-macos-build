# VntApp 1.2.13 desktop builds

The desktop workflow builds Windows x64 and separate macOS Apple Silicon and
Intel bundles. Download a platform artifact from the successful run for the
commit you intend to install. Windows has a standalone ZIP and an Inno Setup
installer. macOS has a ZIP containing the `.app` and a `.dmg`. The workflow
includes SHA-256 checksums. These development artifacts do not have
distribution signing or Apple notarization.

## Reproduce a build

Use Flutter 3.24.5 (Dart 3.5), Rust stable, PowerShell 7, and Git. Use an x64
Windows host with Visual Studio 2022 and its Desktop development with C++
workload, Inno Setup 6, and an x64 Microsoft VC++ redistributable in the
Visual Studio installation. Use a Mac of the target architecture with Xcode,
the command-line tools, and CocoaPods. The workflow records toolchain versions.

From this repository, in a fresh checkout:

```powershell
git clone https://github.com/vnt-dev/VntApp.git app
git -C app switch --detach 4e7356d7e499325fd00a9e178faebac384a0652e
git init app/vnt-source
git -C app/vnt-source fetch --depth 1 https://github.com/vnt-dev/vnt.git 13df028cd9e4eb178c83a966d8aa0207956c5b66
git -C app/vnt-source switch --detach FETCH_HEAD
```

On Windows:

```powershell
./scripts/prepare.ps1 -AppPath ./app -Platform windows
Push-Location app
flutter pub get --enforce-lockfile
flutter test
flutter build windows --release --build-name=1.2.13
Pop-Location
./scripts/package-windows.ps1
Get-ChildItem artifacts -File | Where-Object Extension -ne '.txt' | Get-FileHash
```

On macOS, use `pwsh` for preparation and run the remaining commands in Bash:

```bash
pwsh -File ./scripts/prepare.ps1 -AppPath ./app -Platform macos
cd app
export XCODE_XCCONFIG_FILE="$(mktemp -t vntapp-arch)"
printf 'ARCHS = %s\nONLY_ACTIVE_ARCH = NO\n' "$(uname -m)" > "$XCODE_XCCONFIG_FILE"
if [ "$(uname -m)" = arm64 ]; then
  printf 'MACOSX_DEPLOYMENT_TARGET = 11.0\nALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = NO\n' >> "$XCODE_XCCONFIG_FILE"
fi
flutter pub get --enforce-lockfile
flutter test
flutter build macos --release --build-name=1.2.13
rm "$XCODE_XCCONFIG_FILE"
unset XCODE_XCCONFIG_FILE
bundle=build/macos/Build/Products/Release/vnt_app.app
lipo -archs "$bundle/Contents/MacOS/vnt_app"
hdiutil create -volname 'VntApp 1.2.13' -srcfolder "$bundle" -format UDZO VntApp-1.2.13.dmg
hdiutil verify VntApp-1.2.13.dmg
shasum -a 256 VntApp-1.2.13.dmg
```

## Configuration and verification

Windows stores `config.json` under `%APPDATA%\VntApp`. macOS uses the signed-in
user's `~/Library/Application Support/VntApp/` across both r6 execution modes.
The first launch copies recognized old settings and leaves the original files
in place. Up to five previous snapshots are kept in `backups/`. A prior r6
root-owned profile with the same legacy device ID can be merged at the first
elevated launch. Conflicting profiles are retained with an ` (r6)` suffix.
To recover from a snapshot, quit VntApp, keep a separate copy of the live
`config.json`, and copy the chosen snapshot over `config.json`.

Use a non-production profile for a manual acceptance check:

1. Update over an old installation. Confirm the profiles, default profile,
   connection options, and device identifier still match.
2. On macOS, note the current recent apps in the Dock. Launch VntApp, authorize
   the restart, and quit from the menu bar. Repeat three times and check that
   these launches did not add any VntApp items to the Dock. VntApp starts as a
   menu bar app with a window, so it has no running indicator in the Dock.
   While connected, hide the window and reopen the installed app from Finder.
   The existing window should come forward and the connection should stay up.
3. Open the network binding section. Check that the proxy TUN is absent from
   the physical adapter list. Connect with the proxy TUN running and inspect
   the core log's interface and IPv4. Capture STUN/P2P on the reported adapter.
4. Renew DHCP, then reconnect. Verify the new address in the log. Test both
   fallback settings after disconnecting the selected adapter.
5. Export single and multiple profiles, with and without secrets. Import them
   on the opposite platform. Confirm that unavailable named interfaces switch
   to automatic selection and that imported network parameters are retained.
