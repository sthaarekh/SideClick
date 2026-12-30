# Verification record

Local Command Line Tools, Swift 6.4.2, Apple Silicon. The release script compiled both architectures. The Mach-O load commands report a minimum OS of 13.0. The ad hoc signature passed strict verification across both architectures. AppKit decoded the icon at ten supplied sizes. The project and Info.plist passed plutil syntax validation. Full Xcode was unavailable.

Scripts/test passed 83 checks and a separate bidirectional helper-link test in the unoptimized harness. One run took 104 ms for 100,000 calls to the unmapped drag handler with a reused synthetic event. This excludes event delivery and execution. Offscreen AppKit renders were reviewed at 860 × 580 and 800 × 520. The release app ran for nine seconds without permission setup or logged errors. Two ps samples reported 0.0% CPU and 86,912 then 81,440 KiB RSS. These are short startup observations with no active tap. Background CPU, power and end-to-end latency require hardware measurements.

## Manual release checklist

Record Mac model, OS, mouse, connection type, button numbers and any competing software. Run once on Apple Silicon and once on Intel, including macOS 13. Use throwaway documents for destructive shortcuts.

- [ ] Build and run the shared Xcode scheme. Install in Applications. Open the DMG, drag the app to Applications and eject. Verify that first launch, login and Finder reopen show only the menu bar icon. Choose Settings to open the window, then close it and repeat. Launch with Accessibility off. Check that no mouse events are consumed.
- [ ] Follow onboarding. Grant SideClick Mouse access, then rebuild only the UI and verify remapping still works without a new grant. Deny, grant, revoke and regrant Accessibility. Verify recovery on activation or Check Again. Check no Input Monitoring request appears.
- [ ] Press rear then front thumb buttons, retry with reversed order and test an extra button. Compare the highlighted region to General diagnostics. Confirm an unsupported keyboard-only button does not appear.
- [ ] Map secondary double-click to Hide Application and verify that single right-click still opens the Finder context menu. Confirm secondary single-click is absent from both editors. Test right-button dragging, double-click and hold with the native context menu visible.
- [ ] Assign Notification Center to a spare button and verify opening and closing from two apps. Check that a single click only toggles once and no character appears in an active text field.
- [ ] Confirm primary click always works. Check context menus, middle-click links, drag selection, scrolling, fast repeats and simultaneous buttons. Change profile or pause between down and up. Check for stuck drags or stray releases.
- [ ] Test immediate click, double inside and outside the interval, long press before release, and hold on release. Confirm dragging no longer triggers directional actions. Repeat at both slider extremes. Test a disabled button and Restore Button.
- [ ] Trigger Mission Control and Application Windows from a list with a highlighted row. Verify all windows vs only the active app’s windows and confirm the row selection stays unchanged. Repeat with saved Control-Up and Control-Down.
- [ ] Assign Swipe Between Pages → Previous Space and Next Space with two desktops and a full-screen app. Verify switching and no wraparound. Test Browser History → Back and Forward in a browser. Check a multi-page history and its boundaries. Confirm Switch Windows is absent.
- [ ] Try each window and Spaces command with multiple windows and desktops. Test navigation in Finder and a browser. Verify editing, screenshot, Spotlight and emoji actions. Change a system shortcut and try the recorded substitute.
- [ ] Record Command-C, Command-Shift-T, Option-Command-Left, arrows and F keys. Test bare letters, Escape, focus loss, replacing and clearing. Test the System shortcuts menu and ordered sequences. Hold a physical modifier through execution and verify key-up behavior.
- [ ] Test each media key with an active player and different output devices. Focus an already open app, launch a closed one, open a local folder, file and web URL. Move the file and confirm an error is shown.
- [ ] Add, duplicate, edit, reset and delete app profiles. Verify inheritance, explicit overrides and active profile on app switches. Relaunch. Export JSON, reject malformed input and reimport a trusted file. Confirm remapping starts paused.
- [ ] Test the four-modifier emergency pause, hiding the Dock icon, closing settings, menu bar controls, reset, login approval, logout/login and quitting.
- [ ] Disconnect and reconnect USB and Bluetooth devices, sleep and wake, switch users, and test after a debugger-induced event tap timeout. Verify normal input and no stale pending actions.
- [ ] Inspect all panels in light and dark mode with keyboard navigation, VoiceOver, Increase Contrast and Reduce Motion. Verify action popover recording and file panels on a small display.
- [ ] Compare idle CPU and resident memory after five minutes with settings closed, remapping on and off. Use Instruments Time Profiler and Allocations during high-rate dragging and repeated reconnects. Measure input-to-action latency separately.
- [ ] Verify Developer ID signature, notarization, stapling and Gatekeeper on a clean Mac before distribution.

## Live Mission Control check

With Mission Control closed, run the following in a logged-in desktop session. This deliberately opens Mission Control.

```sh
swiftc -module-cache-path build/cache -DTESTING SideClick/*.swift Tests/Overview.swift -o build/test-overview
build/test-overview
```

The updated executor produced a new Dock window at layer 20 on the development Mac. This is a local indicator, not a portable guarantee or a physical mouse test. The previous direct process invocation exited with status 9 without producing this window.


## Space switching

Run Scripts/test in Terminal. The test creates Core Graphics key events in memory and substitutes a capture closure for posting. The restricted development sandbox stalled during HID source initialization on macOS 27.0.1. The same checks passed outside it. The assertions verify both directions, Control down/up, flags on the two arrow events, and preservation of an already-held Control key.

With detection off, open two Spaces and press the thumb buttons in turn, allowing the transition to finish. General → Diagnostics reports whether macOS sent an active Space change notification within 1.5 seconds of the last request. A manual switch during that interval can also trigger the notification.

On the development Mac, the corrected helper had an active mouse event tap after authorization. The user confirmed both physical side buttons switched desktops.


## Settings window lifecycle

Run the following from a macOS desktop session to test menu-only startup, Finder reopen handling, reuse of the existing settings window and return to menu-only mode after closing it.

```sh
swiftc -module-cache-path build/cache -target "$(uname -m)-apple-macos13" -DTESTING -warnings-as-errors SideClick/*.swift Tests/WindowLifecycle.swift -o build/window-check
build/window-check
```

## Drag-to-install disk image

Open the DMG in Finder. Confirm that SideClick appears on the left and Applications on the right, centered at either end of the track. The background contains only the heading, instructions, track and chevrons. Verify that Applications links to /Applications and dragging the real app icon copies it there. The image includes 584 × 300 and 1168 × 600 background representations for standard and Retina displays.
