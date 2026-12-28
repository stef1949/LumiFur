# Fixes for older app bugs

Branch `fix/older-app-bugs`, based on `fix/scroll-message-length`. Each fix is its own commit, so each can be taken or left. The one exception: the slow-to-fast buttons build on the speed button fix. Nothing was pushed or merged.

**Still to do: try the message speeds on a real visor.** Everything here was checked only with builds, unit tests and the Simulator.

## What changed

**Fancy Mode is hidden.** The switch did nothing, so it is commented out, along with the code that exists only for it. A note at the switch says it is hidden until the effect returns. A saved "fancyMode" setting is kept, and "Reset to Defaults" no longer touches it. The English, German and French names stay in the string catalog.

**The temperature chart uses the unit chosen in the app.** With °F chosen in a German region, the axis showed values such as "29,444444 °C". It now shows "85 °F". It rounds to one decimal place at most. Changing the unit in Settings updates the open chart. The text summary for older iOS versions already used the right unit, so it was not changed.

**The message speed buttons work and can be read.** The labels 100, 150, 200 and 250 were cut off in every language. The app also limited every speed to 100, so all four buttons did the same thing. Now each value is sent as it is. The packet is still two bytes, and 0 still becomes 1. The popover buttons are the only place that sends a speed.

**The speed buttons go from slow to fast.** The visor uses the value as a delay, so a higher value scrolls more slowly. The owner decided to show this as "Slow 1 2 3 4 Fast". The word "Speed" is no longer shown, because the German row would not fit with it. VoiceOver still says it, for example "Speed 1 of 4, slowest". The popover has the same size as before.

**The speed buttons match the visor's own speed.** The buttons first sent 250, 200, 150 and 100. A new visor starts at 4, which is about four times faster than 100, so even "Fast" slowed it down. Button 4 now sends that factory default, and each button is about twice as fast as the one before. The times are calculated from the firmware's formula, 15 + (value - 1) × 235 / 499 in whole milliseconds.

| Button | Value sent | Wait per pixel step |
| --- | --- | --- |
| 1 (slowest) | 240 | about 127 ms |
| 2 | 105 | about 63 ms |
| 3 | 37 | about 31 ms |
| 4 (fastest) | 4 | about 16 ms |

**The "Bluetooth Is Off" screen has its icon.** It asked for a system symbol that does not exist. It now uses the project's own crossed-out Bluetooth symbol. The icons on the other recovery screens still appear.

## What was run

Run after the slow-to-fast change. After the later change to the speed values, only `LumiFurTests` and the Mac Catalyst Debug build (succeeded) were run again. 21 tests passed on `fix/older-app-bugs`. 39 passed on `redesign/hig-2026` (37 Swift Testing, 2 XCTest).

| Check | Result |
| --- | --- |
| Debug builds: iOS with widget, Mac Catalyst, Watch | All succeeded |
| `LumiFurTests` | 21 passed (19 Swift Testing, 2 XCTest) |
| Watch unit tests | 9 passed |
| String catalog script | No problems |
| Refreshing the catalogs from the code | No change, "Fancy Mode" is kept |
| The owner's uncommitted `SettingsView.swift` edit | Merges without a conflict |

The screens were compared before and after on an iPhone 17 Simulator, in a temporary copy of the app with a pretend connection and sample temperatures.

## Not checked

- A real visor or controller.
- A real 375 point wide iPhone. The popover was checked in an app window 375 points wide.
- The popover with larger text sizes or on a Mac.
- °C in a US region was already shown correctly in the Simulator before the fix, so that case shows no difference.
- UI tests.
- Listening to VoiceOver. The button names were read from the Simulator's accessibility information.
