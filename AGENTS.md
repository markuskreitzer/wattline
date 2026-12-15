# Wattline

## Build or install

Use a native Apple silicon shell on macOS 14 or later. Check `uname -m`, `xcode-select -p` and `xcrun --find swiftc`. The build uses Apple's command line tools. No package manager or administrative privileges are required for the default source install.

- For a build request, run `make build` from the root. The app is `build/Wattline.app`.
- For a source install, run `make install` then `open "$HOME/Applications/Wattline.app"`. Verify `codesign --verify "$HOME/Applications/Wattline.app"` and check for the menu bar item. Quit the previous copy before replacing it. Use `make uninstall` for a source install. Use the same `APP_DIR` for a custom destination.
- For a Homebrew install use `brew install --cask markuskreitzer/tap/wattline`. Use `brew upgrade --cask wattline` or `brew uninstall --cask wattline` for that copy. Avoid duplicate installations. Downloaded builds are ad hoc signed. If blocked, use the source build without disabling Gatekeeper.
- Preserve the system battery icon, login preferences and charging configuration unless specifically requested. Do not modify hardware settings or require a privileged helper.

## Source map

- Sources/App/main.swift owns the menu bar, window, sampling timers, sleep handling and screenshot rendering.
- Sources/UI/Panel.swift owns display preferences, in-memory history, charts and the Power, Health and Charger tabs.
- Sources/Sensors/Sensors.swift reads IOKit and System Information, decodes telemetry, computes estimates and handles missing data. Meter.c and Meter.h provide read-only AppleSMC measurements.
- Resources/Info.plist is authoritative for version, executable and bundle identifier. Icon.swift draws the app icon.
- scripts/ contains the build, install, uninstall and ZIP commands. The root build.sh accepts a destination ending in Wattline.app.
- Tests/Fixtures contains synthetic telemetry. Unit tests inject it into Snapshot.decode. Integration tests use isolated app directories. Hardware tests require an internal battery.

## Measurements and privacy

B0AV is pack millivolts and B0AC is signed milliamps. Convert both to SI units before multiplying. PDTR is input watts and PSTR is independent system watts. Positive pack power means charging. Keep external power independent from direction. PowerTelemetryData readings use milliwatts. Pack temperature uses hundredths of a degree Celsius. Use registry fallbacks for missing SMC data. Keep unsupported values unknown. See [the measurement guide](docs/guide.txt).

Keep samples local. Never commit raw registry dumps, real sample logs, serial numbers, credentials, or private signing files. Preserve both MIT notices. Run `make screenshots` only when updating the example readings is intended. It uses local hardware. Inspect all three PNGs and metadata before publishing.

## Validate changes

Use `make format` for Swift, then `make clean ci` and `git diff --check`. Keep Swift formatting consistent with .swift-format. Keep source comments functional. Add regression cases for sign conversion, missing fields, stale estimates and sampling gaps when changing telemetry. Run `make hardware` separately on a MacBook. CI must pass without a physical battery. For UI changes also run `make run` and inspect every tab and menu option.

## Release

1. Set CFBundleShortVersionString to a three-part version in Resources/Info.plist, increment CFBundleVersion, and add a matching second-level heading to CHANGELOG.md. Include platform, signing and installation details.
2. Verify `make ci`, check the hardware on a MacBook, and confirm both remote CI and Quality pass on the intended main commit.
3. For an authorized release, tag that commit with `git tag -a "v$(make -s version)" -m "Wattline $(make -s version)"`, then push the single tag. Never move a published tag. The release workflow checks the version and notes, tests the app, and publishes the ZIP and SHA256SUMS.
4. Download both assets into a clean directory. Run `shasum -a 256 -c SHA256SUMS`, extract the ZIP with ditto, check `codesign --verify --strict Wattline.app` and verify the version and architecture. Ad hoc signing does not establish developer identity or notarization.
5. Update Casks/wattline.rb in markuskreitzer/homebrew-tap to the published version and verified SHA-256. Test the cask and confirm the download matches the GitHub release.
