# Fixes for older app bugs

Branch `fix/older-app-bugs`, based on `fix/scroll-message-length`. Each fix is its own commit, so each can be taken or left. Nothing was pushed or merged.

**Still to do: try the message speeds on a real visor.** Everything here was checked only with builds, unit tests and the Simulator.

## What changed

**Fancy Mode is hidden.** The switch did nothing, so it is commented out, along with the code that exists only for it. A note at the switch says it is hidden until the effect returns. A saved "fancyMode" setting is kept, and "Reset to Defaults" no longer touches it. The English, German and French names stay in the string catalog.

**The temperature chart uses the unit chosen in the app.** With °F chosen in a German region, the axis showed values such as "29,444444 °C". It now shows "85 °F". It rounds to one decimal place at most. Changing the unit in Settings updates the open chart. The text summary for older iOS versions already used the right unit, so it was not changed.

**The message speed buttons work and can be read.** The labels 100, 150, 200 and 250 were cut off in every language. Now they fit in English, German and French. The app also limited every speed to 100, so all four buttons did the same thing. Now each value is sent as it is. The packet is still two bytes, and 0 still becomes 1. The popover buttons are the only place that sends a speed.

**The "Bluetooth Is Off" screen has its icon.** It asked for a system symbol that does not exist. It now uses the project's own crossed-out Bluetooth symbol. The icons on the other recovery screens still appear.

## For the owner to decide

In the visor firmware (`src/core/ScrollState.cpp`), a higher number means a longer delay. So 250 scrolls slowest, although the row is called "Speed". The labels and their order were not changed.

## What was run

Run on commit `6491164`. Only this document was added after it.

| Check | Result |
| --- | --- |
| Debug builds: iOS with widget, Mac Catalyst, Watch | All succeeded |
| `LumiFurTests` | 20 passed (18 Swift Testing, 2 XCTest) |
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
