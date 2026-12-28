# LumiFur redesign

One app on iPhone, iPad, Mac and Apple Watch. The words, symbols, colours and components are shared. The layout is native to each platform.

**Target:** the design of iOS 27, iPadOS 27, macOS 27 and watchOS 27. Older versions keep working (iPhone and iPad from iOS 17.6) with the system's own older look.

**Status:** the shared code and the dashboard were approved on 27 December 2026. Every screen is built.

People use LumiFur one-handed, in a hurry, in the dark or in bright light, and sometimes in the suit. Three questions come first on every platform: is the visor connected, which face is showing, and what happens if I tap this?

## Shared rules

The code is in [`Design/`](../../Design). Files in that folder are compiled into the app, the Watch app and the widgets.

### Colour

| Colour | Means | Never used for |
|---|---|---|
| Accent (system blue) | Can be tapped, or is chosen. Also progress bars, as the system draws them | Status |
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
- **Temperature:** whole degrees at a glance, in the unit chosen in Settings (`TempUnit`), with `thermometer.medium`. The Watch, widgets and Live Activity get the unit with their data and use `Reading.temperature(celsius:unit:)`.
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

### The 27 look

| Apple's direction | What LumiFur does |
|---|---|
| Liquid Glass spreads out what is behind it, has a darker edge, and follows the person's own setting from clear to tinted | Uses system bars, sheets, menus and buttons, which adapt by themselves. No fixed blur, opacity or imitation glass. |
| "Prefer the automatic scroll edge effect style" | No custom bar backgrounds, fades or gradients behind bars. |
| "Reduce the use of toolbar backgrounds and tinted controls" | Toolbar buttons are plain. Only the one main action is filled with the accent colour. |
| iPhone apps can be resized, and iPhone Duo has a compact outer and a regular inner display | Layout follows size classes and the space available. Never the device type, the screen size or a fixed width. |
| Toolbars can move items into an overflow menu | Every item has a title and a symbol. Quick Controls is pinned (`topBarPinnedTrailing`) on 27. |
| Sidebar icons follow the colour people choose | Sidebar icons have no colour of their own. |
| Menu icons "sparingly and with purpose": all items in a group or none | The Controller and View groups all have icons. The system decides whether to show them. |
| Launch screens look like the first screen, without logos or text | A plain background. The logo is in onboarding and About. |
| Widgets are tinted, clear or full colour | Meaning never depends on colour. Values are in the accented group, and the system draws the background. |
| Dynamic Island can be limited in width | Compact and minimal views fit a 28-point circle. |
| Progress shows a real value where there is one | The firmware update shows its percentage and asks before it cancels. |

Anything that needs 26 or 27 is behind `if #available`, and the older version is the plain system control. Never a hand-made copy of the new look.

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
| Mac | Optimized for Mac: native text sizes, controls and title bar. Lists use switches, small icon tiles and pop-up menus, and cards and tiles have the same corners as Mac lists. Sidebar: Dashboard, Settings. The same side panel. In a small window the sidebar hides, and returns with more room unless the person had hidden it. There, the sidebar and the side panel take turns. The window can't get too small for its content. |
| Watch | One list: controller, faces, settings, disconnect. |

Mac and iPad share these menus. Items are disabled when they don't apply, never hidden.

| Menu | Items |
|---|---|
| LumiFur | Settings… ⌘, |
| View | Dashboard ⌘1, Show/Hide Quick Controls ⌥⌘I |
| Controller | Scan for Controllers ⌘R, Stop Scanning, Previous Face ⌘[, Next Face ⌘], Disconnect… |

## Screens

- **Dashboard, connected.** A status card at the top has the name, status, temperature, light and signal. It opens to show the temperature chart. It replaces the unlabelled toolbar cluster and the floating chart. The heading above the grid names the face that is showing.
- **Dashboard, not connected.** Says what's wrong, has one large action, and lists nearby and previously connected controllers. Tapping one connects to it. Before, that list was only in Settings.
- **Quick Controls.** System toggles instead of gradient pills, and the custom message in the same place with separate Send and Clear. Before, tapping an active message erased it.
- **Watch dashboard.** The controller, the current face and Settings fit on the first screen. The iPhone row only appears when the iPhone can't be reached. Disconnect is last and asks first.
- **Settings.** Controller, its settings, then the app's own. Status is shown once. Lists keep a readable width in wide windows but scroll anywhere. Temperature Units works without a controller. Firmware Update is always listed while connected.
- **Advanced.** The same words as elsewhere. "Reconnect Device" is gone: it really scanned, and Scan and Disconnect are one level up. Waveshare Brightness Boost is here, because it depends on the hardware and restarts the controller.
- **Firmware update.** One screen with one next step: check, download, install, finish. Failed and cancelled updates say what to do. An error from the controller replaces "Upload complete". Cancelling asks first. Alpha versions are only offered after turning on Alpha Firmware on this screen. A download that doesn't match its checksum on GitHub can't be installed.
- **App icon.** The same selection style as the faces. Not shown on the Mac, where Xcode registers no alternate icons.
- **Onboarding.** Native pages in light and dark mode, with Back from the second page and text that can grow. It has its own page dot colours, because the system's current dot can't be seen in light mode.
- **What's New and release notes.** One view for all notes, with loading, error and retry. The same main button and a standard Close.
- **About.** System rows for version, privacy, credits and links. The marketing paragraph and feature list are gone.
- **Watch status, faces and settings.** The shared chart style, temperature unit and selection style. Switches are green, as on iPhone.
- **Widgets.** Status, face, temperature and signal in the shared style, and one Next Face button. The gallery shows an example with a connected controller.
- **Live Activity.** Status, face and temperature. The Dynamic Island adapts to the limited width on iOS 27.
- **Strobe settings.** Adapts to its width and uses the shared controls.

## Decisions

- Apple's blue is the accent colour.
- Only the selected face is named, above the grid. Tiles stay large.
- The main screen is called Dashboard.
- Message speed buttons send a speed. They don't show a current one, because the controller doesn't report it.
- Choosing a stored controller stops a running scan, so the app can't connect to the last-used one instead.

## What must not change

Bluetooth behaviour and commands (apart from the decision above), firmware update logic (apart from Alpha Firmware), saved settings, Watch messages, face values and their order, the LumiFur name, logo and app icon artwork. The Custom editor and Fancy Mode stay hidden. Views that compare their inputs to avoid redrawing with every sensor reading must keep doing so.

## Looking at the screens

Debug builds have a demo state that opens no Bluetooth or Watch connection. Start the app with `-LumiFurDemo connected`, or `disconnected`, `scanning`, `connecting`, `failed`, `bluetoothOff` or `permissionDenied`. Add `-LumiFurDemoTab Settings` to start on another tab, and `-LumiFurDemoUpdate uploading` (or `completed`, `failed`, `aborted`, `open`) to show Firmware Update. It is not compiled into release builds.

Screenshots are in [`before/`](before) and [`after/`](after).

## Apple guidance used

[What's new in design](https://developer.apple.com/design/whats-new/) · [What's new in SwiftUI, 2026](https://developer.apple.com/videos/play/wwdc2026/269) · [Layout](https://developer.apple.com/design/human-interface-guidelines/layout) · [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo) · [Scroll views](https://developer.apple.com/design/human-interface-guidelines/scroll-views) · [Menus](https://developer.apple.com/design/human-interface-guidelines/menus) · [Launching](https://developer.apple.com/design/human-interface-guidelines/launching) · [Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding) · [Settings](https://developer.apple.com/design/human-interface-guidelines/settings) · [Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) · [Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets) · [Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) · [Controls](https://developer.apple.com/design/human-interface-guidelines/controls) · [Materials](https://developer.apple.com/design/human-interface-guidelines/materials) · [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) · [Color](https://developer.apple.com/design/human-interface-guidelines/color) · [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars) · [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars) · [Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars) · [The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar) · [Designing for watchOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-watchos)
