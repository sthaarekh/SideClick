# SideClick

A native macOS 13+ menu bar app for configuring generic mouse buttons. SwiftUI, AppKit and system frameworks only. No account, updater, telemetry or network service. A URL action hands a link to the default browser. SideClick itself works offline.

## Install and run

1. [Download SideClick.dmg](https://github.com/sthaarekh/SideClick/releases/download/v1.0.0-preview.4/SideClick.dmg). This preview is ad hoc signed and has not been notarized by Apple. macOS may block it. You can also build from source using the instructions below.
2. Quit any earlier copy. Open the DMG, drag SideClick onto the Applications folder and eject the disk image. Launch SideClick from Applications. It starts in the menu bar, including at login and on first launch.
3. Click the mouse icon in the menu bar, choose Settings and follow setup. In System Settings → Privacy & Security → Accessibility, enable **SideClick Mouse**. Use Show in Finder to reveal the nested helper, then drag it into the Accessibility list. The previous grant for SideClick alone cannot authorize the helper. Return and choose Check Again. If necessary, quit and reopen SideClick. See [Apple’s Accessibility guide](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac).
4. Press the rear and front thumb buttons in that order. Choose your actions or leave the buttons unchanged. Finish Setup enables the configured mappings. Setup can also be revisited from General.
5. Close the window to keep remapping. Use the mouse icon to reopen it or quit. The switch pauses remapping. **Hold Control, Option, Shift and Command together and click to pause immediately.** Release the keys and switch remapping back on when ready.

The tap is mouse-only and needs Accessibility for active interception. SideClick does not request Input Monitoring. It does not capture global typing. The shortcut field handles local key events only while it has recording focus. If access is unavailable there is no interception. Trust is rechecked on activation, wake, mouse changes and manual checks. The SideClick Mouse helper owns the tap and executes assignments. It starts with the app and exits when the app closes. The main app communicates through private per-launch FIFOs, and the helper reads validated settings from the local preferences domain. Only grant access to the helper you built. You may remove the old grant for the main app.

Scripts/engine caches the signed universal helper by its sources and signing identity. Regular UI rebuilds reuse the same binary. Changes to its code, shared model, build script, signing identity, installation path, macOS settings or a clean build with different tools can require a fresh grant. Never replace a running helper manually. See [Apple’s designated requirement guidance](https://developer.apple.com/library/archive/technotes/tn2206/). Check Again retries for up to 30 seconds while settings is visible. If the status says Accessibility granted but the listener is unavailable, quit conflicting mouse utilities and relaunch SideClick.

For repeated local builds, use the same valid Apple Development signing identity and bundle ID, e.g. `SIDECLICK_SIGN_IDENTITY="Apple Development: YOUR NAME (TEAMID)" Scripts/build release`. The script defaults to ad hoc signing when no identity is specified.

## Build and check

From the repository root with Apple developer tools installed, run

```sh
Scripts/build          # native architecture, local ad hoc signature
Scripts/test           # standalone checks, no real input posted
Scripts/render         # offscreen AppKit layout checks under build/
Scripts/build release  # optimized universal application
# Packaging only. These dependencies are not shipped in the app.
python3 -m venv build/packaging
build/packaging/bin/python -m pip install -r Scripts/packaging.txt
Scripts/dmg            # build/SideClick.dmg and build/SHA256SUMS.txt
lipo -archs build/SideClick.app/Contents/MacOS/SideClick
codesign --verify --strict --verbose=2 build/SideClick.app
```

With full Xcode, build using

```sh
xcodebuild -project SideClick.xcodeproj -scheme SideClick -configuration Release \
  -derivedDataPath build/Xcode ONLY_ACTIVE_ARCH=NO build
```

Open SideClick.xcodeproj in Xcode 16 or newer to run on My Mac. The Xcode output is under build/Xcode/Build/Products/Release. Tests run through Scripts/test independently of XCTest. Regenerate the bundled icon with `swift Scripts/Icon.swift`. Scripts/build targets macOS 13 and uses the installed SDK. The Intel compilation omits automatic Swift compatibility archive linking because the local tools ship an ARM-only packs archive. The code uses no parameter packs. Verify on a real Intel Mac before distributing.

## Configure

- **Mouse** pairs an interactive drawing with an inspector. Detect Buttons temporarily passes clicks through, highlights received buttons and selects non-primary buttons. Use General for the raw, zero-based CG button number. Button 4 normally corresponds to CG 3. Additional reported numbers up to 255 are available in the selector.
- **Button Mappings** lists clicks and assigned interactions. Edit interactions opens the full inspector. Secondary Click always passes through to macOS for native context menus and dragging. You can assign double-click, long press and hold actions alongside the native menu. For middle and extra buttons, an assignment takes over the entire button, including its drag and release. Unassigned interactions on those buttons have no native fallback. Restore Button removes all assignments or masks all inherited actions for that app. Primary click cannot be assigned.
- **Gestures** sets the long-press and double-click timing. A lone single click fires on down. With competing gestures it waits for release and, if needed, the double-click interval. Double click is measured from first release to second press. Long press fires at the threshold. Click and hold fires once on release after the threshold. Long press takes precedence if both are set. A recognized gesture consumes the click.
- **Application Profiles** uses bundle IDs. Add an app, then edit its mappings. A globe marks inherited interactions. Use global mapping removes an override. Original masks that interaction. Duplicate To copies explicit overrides to a different app. The editor stays on your choice while the active profile follows the foreground app. Presses keep the mappings captured on down.
- **Shortcuts** use Record Shortcut, then Save. Escape cancels recording. Clear removes the draft for replacement. Choose Original to remove the saved action. Add Shortcut builds sequences of up to 16 chords, spaced 100 ms apart. Select a named System Shortcut at the top of the picker to assign it immediately. Add System Shortcut to Sequence appends the same action to a draft sequence. Modifier-only input and bare letters are rejected.
- **General** controls Dock visibility while Settings is open, login, diagnostics and reset. Login uses SMAppService. Approve the login item in System Settings if requested. Reset returns to onboarding and attempts to turn off enabled login registration. System permission grants remain under your control.

## Local data and limitations

Settings are Codable JSON in UserDefaults in the local.sideclick.SideClick domain. Exported files contain app identifiers, shortcut labels, file paths and URLs. Treat them as private. Only import trusted files. Imports replace profiles and timing, preserve local Dock and onboarding state and pause execution for review. Version 4 removes only secondary single-click overrides. Version 3 preserves older Switch Windows assignments as Command-grave shortcuts. Version 2 removes hold-and-move actions from older profiles and retains other assignments. Local upgrades keep the prior settings in preMigrationBackup. Version 0 upgrades paused. Invalid stored data is backed up under unreadableBackup and defaults are used. Unknown versions and malformed mappings are rejected.

- Mappings apply across devices. IOHIDManager reports matching pointing devices for status only. Receivers, trackpads and virtual devices can affect the count. CG events cannot reliably identify the physical source. Overlapping presses with the same number from different mice cannot be distinguished. Buttons exposed only as keyboard events, vendor HID reports or scroll events are outside scope.
- **Notification Center** is available under System Shortcuts. SideClick tries to press the menu-bar clock using Accessibility and falls back to [Fn-N](https://support.apple.com/guide/mac-help/mchlc06d1059/mac) if the clock is unavailable. Availability depends on macOS and keyboard settings.
- Mission Control and Application Windows open the Mission Control app through NSWorkspace, including saved Control-Up and Control-Down chords. The [Application Windows argument](https://apple.stackexchange.com/questions/105361/terminal-commands-for-application-windows-and-show-desktop-in-mountain-lion) is undocumented and may vary by macOS version. No arrow keys are sent for these actions.
- Window, navigation and productivity presets generally send default US-position shortcuts. Check Keyboard → Keyboard Shortcuts and application menus. Swipe Between Pages moves to the previous or next macOS Space with Control-Left or Control-Right, including full-screen apps. At the first or last Space there is no wraparound. Keep Detect Buttons off when testing. General → Diagnostics reports the latest switch request and whether macOS reported a Space change. The helper uses physical arrow flags and Control key transitions for the [macOS 27 shortcut behavior](https://github.com/AprilNEA/OpenLogi/issues/1653). Browser History uses Command-[ and Command-] for Back and Forward. Show desktop uses Fn-F11, and Spaces require configured desktops. Close window presses the focused window’s accessible close button. Apps without that control may reject it. System-reserved combinations, alternate layouts, protected contexts and games can behave differently.
- Media actions post system-defined AppKit key events. Their interpretation depends on macOS, the active player and audio output. There is no guarantee a particular player accepts transport keys. Launch and open use NSWorkspace and stored paths. Moved files must be reselected. URL actions support HTTP and HTTPS.
- A sequence targets whichever app has focus at each step. Delayed actions can run after focus changes. Sequence timing does not wait for another app to load. Pausing cancels pending gestures and remaining sequence steps.
- The app includes VoiceOver labels, native controls, semantic colors and no required motion. Offscreen snapshots do not reliably capture active-window materials, sidebar selection or title-bar effects. Use the [manual checklist](TESTING.md) before release.

## Distribution

The local build is ad hoc signed. For distribution, choose a unique bundle identifier in Info.plist and App.xcconfig and adjust the matching preferences domain in MouseEngine/Main.swift and helper identifier in MouseEngine/Info.plist, use your own Developer ID Application identity and enable hardened runtime. Build and test first. With valid Apple credentials configured in a notarytool Keychain profile named SideClick, run

```sh
APP=build/SideClick.app
codesign --force --timestamp --options runtime --sign "Developer ID Application: YOUR NAME (TEAMID)" "$APP/Contents/Helpers/SideClick Mouse.app"
codesign --force --timestamp --options runtime --sign "Developer ID Application: YOUR NAME (TEAMID)" "$APP"
codesign --verify --strict --verbose=2 "$APP"
ditto -c -k --keepParent "$APP" build/SideClick-submit.zip
xcrun notarytool submit build/SideClick-submit.zip --keychain-profile SideClick --wait
# Continue only after acceptance
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=4 "$APP"
Scripts/dmg
xcrun notarytool submit build/SideClick.dmg --keychain-profile SideClick --wait
# After acceptance
xcrun stapler staple build/SideClick.dmg
xcrun stapler validate build/SideClick.dmg
(cd build && shasum -a 256 SideClick.dmg > SHA256SUMS.txt)
```

Distribution requires network access to Apple. Never put credentials in this repository. See [Apple’s notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow). Test the downloaded archive on a clean Mac.
