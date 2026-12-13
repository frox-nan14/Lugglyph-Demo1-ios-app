# Lugglyph

Native SwiftUI app for Lugglyph (拾途签). Every trip leaves a tag. / 每段旅程，留下一枚签。

## Run in Xcode

1. Open `Lugglyph.xcworkspace` in Xcode 26.6 or later. The delivery ZIP includes the installed CocoaPods dependencies; no `pod install` is required after extraction. Select the shared **Lugglyph** scheme and an iPhone simulator, then choose **Product → Run**. The app's minimum deployment target is iOS 17.
2. To load the local products, launch from Xcode with the supplied Run configuration. **Edit Scheme → Run → Options → StoreKit Configuration** should show `Lugglyph.storekit`. It contains `com.chenenmei.lugglyph.pro.monthly` and `com.chenenmei.lugglyph.pro.yearly` at test-only prices, with no trial. Running outside Xcode does not activate the local store.
3. The app target bundles `Resources/Assets.xcassets`, `destinations.json`, and the fonts registered in `Resources/Info.plist`. The SIL Open Font License texts are in `Resources/Fonts` and bundled with the fonts.
4. Backups use the exported type `app.roamio.backup`, extension `roamiobackup`, containing `backup.json` and a `Photos/` folder.
5. Before App Store submission, set the App Store name to **Lugglyph**, the English subtitle to **Travel Journal & Luggage Tags**, and the Simplified Chinese name to **拾途签**, subject to availability. Configure signing and App Store Connect products, and supply final privacy, terms and support details.

### Xcode troubleshooting

- **Unable to open base configuration reference file** or **Unable to load contents of file list** for `Pods-Lugglyph`: extract the entire ZIP and open `Lugglyph.xcworkspace`, not `Lugglyph.xcodeproj`. If the `Pods` folder is missing, run `pod install --deployment` with CocoaPods 1.17.0 in the folder containing `Podfile` before reopening the workspace.
- **Signing for “Lugglyph” requires a development team**: choose an iPhone simulator in the run destination menu to test without a team. To run on a physical iPhone, add your Apple Account in **Xcode → Settings → Accounts**, then open the **Lugglyph** target’s **Signing & Capabilities**, enable **Automatically manage signing**, and select your team. The project does not ship a development team.
- **Failed Registering Bundle Identifier** or **No profiles**: the app now uses `com.chenenmei.lugglyph`. Confirm the target is using that identifier and select your Team so Xcode can register it and create a profile. The new identifier installs into a separate app data container: export a backup from the old app before removing it, then import that backup in the new app. The backing store format and backup type have not changed.

### Enable Gaode (AMap) on an iPhone

1. The private ZIP includes the Gaode **iOS** Maps SDK configuration for `com.chenenmei.lugglyph`. Gaode keys are registered to a specific bundle ID; a key for the previous bundle ID will not work.
2. Build and run the workspace on a physical iPhone. Open Travel Globe, zoom into the street map, and choose **Enable Gaode Map**. Review and accept the privacy notice. Before distribution, verify that the notice and your app privacy policy disclose the SDK's current data practices.
3. If you later replace the key, configure the exact bundle ID in the [Gaode developer console](https://console.amap.com/) and update both `AMapAPIKey` and `AMapAPIKeyBundleIdentifier` in your local `Resources/Info.plist`.

Apple Maps is used automatically if the key or its bundle binding is missing or does not match, without consent, on the Simulator, or when Gaode reports a map-load failure. AMap3DMap 11.3.300 ships a device-only arm64 binary. The Podfile keeps the vendor framework off the Simulator link line.

`Tests/LogicTests` is not part of the app target. Run its standalone checks with:

```sh
swiftc Domain/*.swift Tests/LogicTests/main.swift -o /tmp/LugglyphLogicTests
/tmp/LugglyphLogicTests
```

On macOS 14 or later with Xcode, you can also run the in-memory SwiftData
completion and backup checks:

```sh
swiftc -D LUGGLYPH_SWIFTDATA_TESTS Domain/*.swift Models/Models.swift \
  Services/{TripRepository,PhotoStore,StatsService,BackupDocument,BackupService}.swift \
  Tests/LogicTests/main.swift -o /tmp/LugglyphSwiftDataTests
/tmp/LugglyphSwiftDataTests
```

## Layout

| Folder | Contents |
|---|---|
| `App/` | App entry, model container, Pro store start |
| `DesignSystem/` | Tokens (colour, type, spacing, radius, motion), paper grain modifier |
| `Models/` | SwiftData models |
| `Domain/` | Foundation-only rules: enums, `TripRules`, `TripDraft`, `BackupPlan` |
| `Tests/LogicTests/` | Command-line checks for `Domain/` |
| `Navigation/` | Tab shell, typed routes, sheet routes |
| `Components/` | Shared controls, glass tab bar, trip card and stack |
| `Features/Trips/` | Trips home, editor, activity, trip detail |
| `Features/Collection/` | Travel-tag collection and detail |
| `Features/Globe/` | Interactive SceneKit globe and native street maps |
| `Features/Settings/` | Settings, Pro paywall and data backup |
| `Services/` | `TripRepository`, `BackupService`, `StatsService`, StoreKit 2 store, photo file storage, backup document |
| `Resources/` | Fonts, asset catalog, tab icons, paper grain |

## Implemented surfaces

- `Components/LugglyphControls.swift`: button styles, shared glass treatment, and the raster Lugglyph wordmark.
- `Components/LugglyphTabBar.swift`: Liquid Glass capsule (regular material on iOS 17–25), with existing tab icons and an animated selection pill.
- `Features/Trips/TripEditorSheet.swift`: create/edit trips with a 12-region album-base picker, discard confirmation, and shorten-trip confirmation.
- `Features/Trips/ActivitySheet.swift`: create and edit activities, with separate date/time rows and an Icon & Color selector offering 17 icons and four preset colors. Automatic suggestions use the activity name, location and category; manual choices are preserved in backups.
- `Features/Trips/TripOverviewView.swift`: trip overview/status, daily itinerary, journal/photos entry points, complete-trip sheet, and delete confirmation.
- `Features/Trips/TripDetailView.swift`: retained detail and photo rendering components.
- `Features/Collection/CollectionView.swift`: Collection home and year filter, owner-supplied official luggage-tag artwork, official artwork selection, and an `ImageRenderer` → PNG → `ShareLink` export sheet. Only tags with available official artwork can be displayed or exported; users cannot upload designs or customize tag colors. Tag and Story templates use standard 2× Free output and 4× Pro output; Story and locked templates route to Pro.
- `Features/Globe/`: textured SceneKit sphere with drag rotation and rotation-only marker fly-to, plus a zoom transition into Gaode or Apple Maps. Zoom out or use the globe button to return; both map surfaces retain trip pins.
- `Features/Settings/SettingsView.swift` and `SettingsExtras.swift`: Settings, Appearance, Info, StoreKit 2 Pro and purchase-result surfaces, native subscription management, Trip Limit, and backup export/import feedback.

## Trips and motion

- `Components/TripCard.swift` and `TripCardStack.swift` use the 12 painted album bases in `Resources/Assets.xcassets/AlbumBase/<region>` (1200×1360 with a 24 px transparent margin). Main cards show live status, title, date range, inclusive duration (`1 Day` / `6 Days`) and destination. The home arrow opens trip details for editing; the detail card has no arrow. The circular stack uses a 19 pt peek, 5.2% scale step, and 14% dim per level; the front card flies left at −115% / −7°. Swipe threshold is 70 pt or 500 pt/s, and a rear card can be tapped to bring it forward. The approved Home design uses accessible page dots instead of the prototype's numeric pager. Reduce Motion uses a fade only.
- `TripRegion` has 12 cases (7 continents and 5 oceans). `TripRegion.resolve` maps legacy `"polar"` to Antarctica and `"islandsAndOceans"` to Pacific Ocean.
- Motion tokens follow Make: standard 0.42/0.14, card 0.50/0.22, snappy 0.28/0.10, gentle 0.70/0.18, plus the 0.20 s reduced-motion fade. `quick` remains an extra press-feedback token. Home layout intentionally keeps the user's 64 pt tab bar and 48 pt plus button instead of Make's generic 68/56 pt values.

## Trip interaction flows

- `Features/Trips/ItineraryView.swift` provides day chips, expand/collapse all, activity rows, empty-day copy, and the Day Title sheet. Activities can be added, edited, moved between days, or deleted.
- `Features/Trips/NotesView.swift` provides the trip journal and title/body editor with a 450 ms autosave debounce, word count, and saved status.
- `Features/Trips/PhotosView.swift` uses the system `PhotosPicker`, stores selected images locally, provides a paged full-screen viewer, and confirms removal without deleting the original library photo.
- `Features/Trips/TripOverviewView.swift` offers early completion with the scheduled-end warning. All completed trips count toward Travel Globe; the Tag Created cover appears only when official artwork is available.
- `WordmarkView` uses the transparent `lugglyph_wordmark` raster including its yellow underline. The home wordmark size is 38; the Trips subtitle is “Every trip leaves a tag.” in 12 pt Poppins-Medium.
- Use **Check In for Travel Tag** on a trip after arriving. The app requests location only on demand and awards at most one tag per trip, based on the closest official location within 50 km: Tokyo, Paris, New York, Rome, Bali, London, Bangkok, Hong Kong or Beijing. Tokyo has four selectable official prints. Completing trips does not award tags. Legacy supported tags remain available; unsupported legacy tags stay in the local store but are hidden from Collection, Globe, sharing and export. New designs must be supplied by the owner and bundled with the app.
- Home uses the 44 pt filter, 32 pt dot pager, separate 60 pt create region with a centered 48 pt cream plus button, and 64 pt floating tab bar with 16 pt side insets. The tab bar has 6 pt inner padding, cream selected pill, 22 pt icons, 11 pt labels, and selection haptics. The plus is above the bar; there is no Create Trip pill or numeric pager. Stack/grid preference is persisted as `tripsLayout`.
- Make spacing/radius/motion values are reflected in `DesignSystem/LugglyphTokens.swift`; `PaperGrain` uses multiply 50% and soft-light 55%. Existing palette values were left unchanged where they differ: `surfaceRaised` `#26262B` vs Make `surface2` `#26262C`, `inkOnCard` `#16161B` vs Make `ink` `#16181F`, and `textSecondary` `#B9B6AE` vs Make `mist` `#BDB7AC`. Supporting Make colors are separate tokens. Generic Make tab-bar/FAB defaults are superseded by the user-approved Home geometry.
- Settings Appearance persists paper texture, reduced-motion preference (combined with the system Reduce Motion setting), and Trips layout. Privacy/Terms/Support are draft informational screens like Make; product IDs and legal contact details remain placeholders.
- Backup import always adds non-conflicting trips. When IDs conflict, the alert offers **Replace Existing** (replace only conflicting local trips) or **Keep Both** (re-identify the conflicting backup trips and their child records and save photos under fresh filenames). With no conflicts, import starts directly without an alert; successful imports use the existing Import Done feedback sheet.
