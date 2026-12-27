# LumiFur redesign

One app on iPhone, iPad, Mac and Apple Watch. The words, symbols, colours and components are shared. The layout is native to each platform.

**Status:** the shared code and the dashboard are built as the example. The other screens in this spec are not redesigned yet. They wait for approval.

People use LumiFur one-handed, in a hurry, in the dark or in bright light, and sometimes in the suit. Three questions come first on every platform: is the visor connected, which face is showing, and what happens if I tap this?

## Shared rules

The code is in [`Design/`](../../Design). Files in that folder are compiled into the app, the Watch app and the widgets.

### Colour

| Colour | Means | Never used for |
|---|---|---|
| Accent (system blue) | Can be tapped, or is chosen | Status |
| Green | Connected, or switched on in a system toggle (blue on Mac, as the system draws it) | Decoration |
| Orange | Something needs attention | Being busy or disconnected |
| Red | A destructive action, such as Disconnect | Status |
| Grey (secondary) | Ordinary: not connected, scanning, connecting | |

Icon tiles in settings lists have fixed colours, as in Apple's Settings app. They help people find a row and never show its state. Status always has a word and its own symbol as well as a colour.

### Status (`ConnectionStatus.swift`)

| State | Words | Symbol | Colour |
|---|---|---|---|
| Connected | Connected | `checkmark.circle.fill` | green |
| Scanning, connecting, reconnecting | Scanning… / Connecting… / Reconnecting… | `antenna.radiowaves.left.and.right` | grey |
| Disconnected, unknown | Not Connected | `antenna.radiowaves.left.and.right.slash` | grey |
| Failed, Bluetooth off | Connection Failed / Bluetooth Off | `exclamationmark.circle.fill` | orange |

The stored raw values stay in English because the Watch and widgets read them.

### Readings (`Measurements.swift`)

- **Signal:** Weak, Fair, Good or Strong with `cellularbars`. The dBm value is only for people who turn on signal monitoring in Advanced.
- **Temperature:** whole degrees at a glance, in the chosen unit, with `thermometer.medium`.
- **Light:** always with its unit (120 lx) and `sun.max`.

### Names

| Use | Instead of |
|---|---|
| Face | View |
| Controller | Device |
| Scan for Controllers | Scan for Devices |
| Connect / Disconnect | Connect Controller, Disconnect Device |
| Auto-Brightness | Auto Brightness |
| Maw Brightness Override | Max Maw Brightness |

Setting names, symbols and tile colours come from `ControllerSetting`.

### Components

- **Face tile** (`FaceTile`): an opaque tile. The chosen face is filled with the accent colour and has a checkmark. Faces stored as words ("rainbow fluid") are drawn as pictures.
- **Card** (`cardBackground`): opaque, like a group in Settings.
- **Main action** (`mainActionStyle`): one large button per screen. Liquid Glass on iOS 26 and later, bordered prominent before that.
- **Settings row** (`SettingsLabel`): icon tile and name, with a system toggle or picker.

### Layout, materials, motion and haptics

- Spacing is 4, 12 or 20. Tiles have a 20-point radius (14 on the Watch), cards 26.
- Liquid Glass is only for bars and controls that float above content, and mostly comes from the system. Content is opaque.
- Exception: the Quick Controls sheet is opaque. The system's glass sheet let the bright face tiles show through the switches.
- Motion is short and shows a change. With Reduce Motion, content changes without moving.
- A tap that changes the face gives selection feedback. Changes from the Watch don't.

## Navigation

| Platform | Structure |
|---|---|
| iPhone | Tab bar: Dashboard, Settings. Quick Controls opens as a sheet. |
| iPad | The same tab bar. Quick Controls is a side panel next to the faces and becomes a sheet in narrow windows. |
| Mac | Sidebar: Dashboard, Settings. The same side panel. The window can't get too small for its content. |
| Watch | One list: controller, faces, settings, disconnect. |

Mac and iPad share these menus. Items are disabled when they don't apply, never hidden.

| Menu | Items |
|---|---|
| LumiFur | Settings… ⌘, |
| View | Dashboard ⌘1, Show/Hide Quick Controls ⌥⌘I |
| Controller | Scan for Controllers ⌘R, Stop Scanning, Previous Face ⌘[, Next Face ⌘], Disconnect… |

## Screens

### Built

- **Dashboard, connected.** A status card at the top has the name, status, temperature, light and signal. It opens to show the temperature chart. It replaces the unlabelled toolbar cluster and the floating chart. The heading above the grid names the face that is showing.
- **Dashboard, not connected.** Says what's wrong, has one large action, and lists nearby and previously connected controllers. Tapping one connects to it. Before, that list was only in Settings.
- **Quick Controls.** System toggles instead of gradient pills, and the custom message in the same place with separate Send and Clear. Before, tapping an active message erased it.
- **Watch dashboard.** The controller, the current face and Settings fit on the first screen. The iPhone row only appears when the iPhone can't be reached. Disconnect is last and asks first.

### Planned, after approval

| Screen | Change |
|---|---|
| Settings | Remove status that is shown twice. Keep rows at a readable width on iPad and Mac. Keep Temperature Units available without a controller. |
| Advanced | The same words as elsewhere. Disconnect asks first. "Reconnect Device" really scans, so rename it. |
| Firmware update | One clear flow from review to finish. Show failed and cancelled updates. Add Done. No change to the update logic. |
| Icon picker | Shared selection style. |
| Onboarding | Follow light and dark mode. No Back on the first page. Margins around the button. Text that can grow. |
| What's New | The same main button and a standard way to close. |
| About | System rows with larger targets. Consistent English spelling. |
| Watch status and faces | Shared chart style and temperature format. |
| Widgets | Shared status, signal and face names. No Wi-Fi symbols. Remove decoration that competes with the data. |
| Live Activity | Shared status. Remove symbols and chips that don't show a real state. |
| Strobe settings | Adapt its width and use the shared control styles. |

## What must not change

Bluetooth behaviour and commands, firmware update logic, saved settings, Watch messages, face values and their order, the LumiFur name, logo and app icons. The Custom editor and Fancy Mode stay hidden. Views that compare their inputs to avoid redrawing with every sensor reading must keep doing so.

## Looking at the screens

Debug builds have a demo state that opens no Bluetooth or Watch connection. Start the app with `-LumiFurDemo connected`, or `disconnected`, `scanning`, `connecting`, `failed`, `bluetoothOff` or `permissionDenied`. Add `-LumiFurDemoTab Settings` to start on another tab. It is not compiled into release builds.

Screenshots are in [`before/`](before) and [`example/`](example).

## Apple guidance used

[Materials](https://developer.apple.com/design/human-interface-guidelines/materials) · [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) · [Color](https://developer.apple.com/design/human-interface-guidelines/color) · [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars) · [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars) · [Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars) · [The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar) · [Designing for watchOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-watchos)
