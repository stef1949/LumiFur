# Implementer report: German and French

Branch `l10n/implementer`, based on `d5c0031`. Nothing was pushed or merged.

## What changed

- German (de) and French (fr) are known regions of `LumiFur.xcodeproj`.
- All six string catalogs have German and French drafts. Every draft has the state `needs_review`.
- Text that passed through `String` now localises. Views take `LocalizedStringResource`. Other code uses `String(localized:)`.
- `ConnectionState` has a new `localizedLabel`. Raw values are unchanged. The widget and the Watch convert to the label only when drawing.
- The Watch still searches the English replies from the iPhone. It swaps the five known failure replies for translated text only for display (`displayText(forReply:)`).
- Temperatures, percentages and remaining times follow the locale. The widget formats the temperature from the last reading in the snapshot. It uses the stored text only when there are no readings.
- The Live Activity shows the real controller name instead of "LF-052618".
- The Watch app's display name is "LumiFur".
- Two typos are fixed (splash text, "diplayed").

## Files and lines

Line numbers are the start of each change on this branch.

- `LumiFur Widget/LumiFur_Widget.swift`: 39, 61, 78, 82, 126, 135, 151, 190, 201, 248, 262, 281, 285, 313, 324, 394
- `LumiFur Widget/LumiFur_WidgetLiveActivity.swift`: 122, 310, 344, 355
- `LumiFur.xcodeproj/project.pbxproj`: 209, 717, 947, 979
- `LumiFur/About Page/InfoView.swift`: 14, 122, 124
- `LumiFur/About Page/PrivacyPolicyView.swift`: 66
- `LumiFur/ChartView.swift`: 194, 312
- `LumiFur/Connectivity/avm/AccessoryNotificationParser.swift`: 95, 97, 99, 101, 103
- `LumiFur/Connectivity/avm/AccessoryTypes.swift`: 42
- `LumiFur/Connectivity/avm/AccessoryViewModel+Activity.swift`: 158
- `LumiFur/Connectivity/avm/AccessoryViewModel.swift`: 88, 99, 112, 114, 116, 118, 120, 122, 124, 126, 128, 130, 132, 175, 177, 179, 182, 184, 186, 188, 232, 274, 635, 652, 907, 911, 939, 955, 992, 997, 1190, 1279
- `LumiFur/Connectivity/avm/BLEClient.swift`: 588, 597, 616, 623, 633, 652, 735, 864, 866, 868, 870, 872
- `LumiFur/ContentView.swift`: 275, 353, 363, 402, 453, 472, 636, 643, 1145, 1147, 1149, 1151, 1153, 1155, 1157, 1159, 1161, 1163, 1165, 1172, 1174, 1176, 1178, 1180, 1182, 1184, 1186, 1188, 1190, 1192, 1238, 1240, 1311, 1324, 1332
- `LumiFur/FaceCellView.swift`: 111
- `LumiFur/Onboarding/OnboardingData.swift`: 16, 33, 50, 68
- `LumiFur/Onboarding/OnboardingModel.swift`: 13
- `LumiFur/Onboarding/OnboardingView.swift`: 109, 115
- `LumiFur/SettingsPage/IconPickerView.swift`: 18, 27, 184, 192, 214
- `LumiFur/SettingsPage/OTAUpdateView.swift`: 73, 79, 213, 228, 242, 252, 260, 267, 270, 275, 286, 289, 291, 293, 309, 314, 328, 330, 383, 388, 400, 418, 428, 451, 458, 468, 490
- `LumiFur/SettingsPage/ReleaseNotesView.swift`: 15, 38, 49, 60
- `LumiFur/SettingsPage/SettingsView.swift`: 277, 280, 285, 343, 372, 389, 484, 486, 488, 490, 492, 495, 497, 515, 561, 606, 637, 665, 699, 716, 740, 763, 768, 783, 793, 909
- `LumiFur/SharedViews/GitHubRelease.swift`: 186, 188, 191, 193, 195
- `LumiFur/SharedViews/OptionToggleView.swift`: 55, 70
- `LumiFur/SharedViews/SharedKeys.swift`: 91, 434
- `LumiFur/SharedViews/StatusSectionView.swift`: 81
- `LumiFur/SharedViews/ViewExtensions.swift`: 52, 54, 56, 67, 70
- `LumiFur/StrobeControlsView.swift`: 40
- `LumiFur/splashView.swift`: 74
- `LumiFurTests/AccessoryViewModelTests.swift`: 52, 59
- `LumiFurWatchOS Watch App/ContentView.swift`: 33
- `LumiFurWatchOS Watch App/FacePickerView.swift`: 100
- `LumiFurWatchOS Watch App/WatchConnectivityManager.swift`: 291, 299, 306, 356, 358, 360, 362
- `LumiFurWatchOS Watch App/WatchDashboardView.swift`: 46, 79, 98, 100
- `LumiFurWatchOS Watch App/WatchModels.swift`: 12, 20, 44
- `LumiFurWatchOS Watch App/WatchStatusView.swift`: 82, 84
- `Localizable.xcstrings` and `InfoPlist.xcstrings` in `LumiFur/`, `LumiFur Widget/` and `LumiFurWatchOS Watch App/`

## Decisions to know about

- **ContentView.swift path.** `project.pbxproj:209` pointed to `ContentView.swift` with an absolute path in the owner's main checkout. Every other checkout compiled that copy, not its own. The path is now relative to the project (commit `8752f98`). In the main checkout it is the same file. This was not in the task, but this branch could not be built or checked without it.
- The first test baseline compiled the main checkout's `ContentView.swift`. That file had no changes from `d5c0031`, so the baseline is valid.
- A controller without a name is still saved as "Unknown". The key `controller.name.unknown` is used only when showing it.
- Firmware "N/A" and "Unknown" stay as internal markers. They are translated only when shown.
- `temperatureText` is still sent and saved as text, but it now uses the iPhone's number format. No Codable field changed.
- The remaining update time now uses the system's short duration format, such as "1h 5m" or "5min".
- Bluetooth error messages are translated where they are created. The same text goes to the log, so those log lines can be German or French.
- Keys used only by unused code, and texts such as "LumiFur", "UwU" and "°C", are marked `shouldTranslate = false`.
- Nothing in the app is counted, so there are no plural variations.

## Changes after the review

The numbers are the reviewer's problem numbers in `docs/l10n/reviewer.md`. All other problems are left for the owner.

- **1, Fancy Mode:** now "Effektmodus" / "Mode effets visuels". The translator comment says it affects the app only, not the visor. The switch does the same as before.
- **2, widget text cut off:**
  - Medium widget button: shows the full "Next View" text where it fits, otherwise the short form "Weiter" / "Suiv." (new key `nextView.short`). VoiceOver always reads the full text.
  - Small widget: shows "View: 23" where it fits, otherwise only "23" next to the display icon. VoiceOver always reads "View: 23".
  - Shrinking the text with `minimumScaleFactor` was tried and dropped. It also made text smaller where it already fitted, in English too.
- **4, "Bluetooth Unavailable":** German is now "Bluetooth nicht verfügbar".
- **5, French upload wording:** "%@ uploaded" is now "%@ envoyé". All upload texts use envoi / envoyer.
- **6, "Bluetooth Permission":** now "Bluetooth-Zugriff nötig" / "Accès Bluetooth requis".

## What was run

These are the results after the review changes.

Xcode 27.3, `CODE_SIGNING_ALLOWED=NO`.

| Check | Result |
| --- | --- |
| Scheme `LumiFur`, generic iOS Simulator (with widget) | Build succeeded |
| Scheme `LumiFur`, generic Mac Catalyst | Build succeeded |
| Scheme `LumiFurWatchOS Watch App`, generic watchOS Simulator | Build succeeded |
| `LumiFurTests`, iPhone 17, iOS 27.0, English | 13 passed: 11 Swift Testing tests and 2 XCTest template tests |
| `LumiFurWatchOS Watch AppTests`, watchOS 27.0, English | 9 passed, same as the audit baseline |
| `de.lproj` and `fr.lproj` in the built app, widget and Watch app | Present, with Localizable and InfoPlist strings (app 342 + 5, widget 27 + 1, Watch 97 + 3) |
| Script check of all catalogs | No missing translation, no placeholder mismatch, no stale key |
| Second `-exportLocalizations` run (de, fr) | Exit 0, catalogs unchanged |
| `git diff d5c0031` | No change to `AccessoryCommandEncoder.swift`, `SharedOptions.swift`, `WatchOSConnectivity.swift`, UUIDs, raw values or saved keys |

The Mac Catalyst build has no widget inside it. The project does not embed it there.

An earlier version of this report said 11 `LumiFurTests`. The reviewer's 13 is right. Xcode logs the two test systems separately, and only the Swift Testing count was read. The two others, `testExample` and `testPerformanceExample` in `LumiFurTests.swift`, are empty templates. They ran and passed each time.

One Watch test run stopped before any test started, because Apple's asset compiler crashed while two builds ran at once. The same commit passed when run again alone.

Looked at in the Simulator (iPhone 17, iOS 27.0):

- The toolbar states "Bluetooth-Zugriff nötig", "Bluetooth nicht verfügbar" and "Accès Bluetooth requis" fit. The states were forced in a temporary copy of the app.
- The small and medium widgets in the real widget gallery, in German and French. Nothing named in problem 2 is cut.
- The same widgets drawn in a test app, in German, French and English, 141 to 170 points high and with view numbers 1, 23 and 200. The view number is always complete.
- At normal text size, English is identical pixel for pixel to before. The one exception is view 200 in the 141 point widget, where "View: 2…" is now "200".

## Not checked

- Only the toolbar states and widgets above were looked at on a screen. The reviewer checked the other screens before these changes.
- At 292 points wide, the size used with Display Zoom on the smallest iPhones, the medium widget button is still cut in every language. English shows "N…" there, as before.
- No test with a real controller, a paired Watch or a real Live Activity.
- UI tests were not run.
- Unit tests ran in English only, on iOS 27.0 and watchOS 27.0 with the deployment target raised on the command line.
- `FirmwareUpdateDomainTests.swift` is not in the project, so it did not run.

## Open points

- The owner's main checkout has uncommitted changes in `SettingsView.swift`. This branch changes that file too, so a merge conflict is possible.
- `ChartView.swift:158`: the chart axis uses a format that lets the system pick the unit. It may ignore the °C/°F choice in some regions. This was there before and was not changed.
- `IconPickerView.swift:214`: this text is in code that is never compiled for the app's platforms, so it is not in the catalog.
- System error texts follow the system language. GitHub server details stay as sent.

## Text that may be too long

- Toolbar: "Verbindungsfehler", "Bluetooth indisponible", "Erreur de connexion".
- Medium widget: "Verbindung fehlgeschlagen" as the headline; temperatures in the 70-point column ("24,5 °C" is one character longer).
- Quick controls: "Beschleunigungssensor", "Message personnalisé".
- Settings toggles: "Waveshare-Helligkeitsverstärkung", "Luminosité augmentée Waveshare", "Mindestwert der Auto-Helligkeit".
- Watch rows: "Beschleunigungssensor", "Luminosité max. de la gueule", "Watch-Verbindung nicht verfügbar".
- Onboarding: the French and German texts on pages 1 to 3 (3 lines at most).
- "What's New" title: "Nouveautés de LumiFur" (240 points wide).
- OTA badge: "Mise à jour disponible".

## Check these translations first

- Glossary terms in context: "Polarlichtmodus", "Mode Aurore", "Maul-Helligkeit", "Luminosité de gueule forcée".
- "Fancy Mode": "Effektmodus" / "Mode effets visuels".
- "Next View", short form: "Weiter" / "Suiv.".
- "Boop Behavior", "Advanced Boop 1/2/4".
- "Waveshare Brightness Boost" and "Auto-Brightness Floor".
- "Accessory" and "Peripheral": German uses "Gerät"; French uses "accessoire" and "périphérique".
- Bluetooth "characteristic": "Merkmal" / "caractéristique".
- "Updated %@": "Aktualisiert vor %@" / "Mis à jour il y a %@", because the system adds only the duration.
- "Wrist Flick": "Handgelenkgeste" / "Coup de poignet".
- "Custom" (tab and icon name): "Eigene" / "Perso".
- The Bluetooth and motion permission texts, because Apple reviews them.
