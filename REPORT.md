# Lugglyph · Round 12

Round 12 adds separate official and personal tag libraries, a dedicated Globe tab, destination discovery, and a Lugglyph project rename.

## Tag libraries and Pro

- **All Tags** shows all 12 official artwork variants across 9 cities. Only the saved variant is shown in color; the rest are gray. The empty suitcase is retained above the catalog before the first collection.
- **My Tags** shows one saved tag per city with its selected artwork and visit history. The year filter applies to this library only. With no saved tags, the suitcase is shown without the catalog.
- Tokyo's Blue, Cream, and Gold variants require Pro. A non-Pro user can still check in for a city's free default. Pro variants are gray and badged in the catalog and in the artwork chooser, and open the paywall when tapped. Previously saved Pro artwork remains in My Tags as a gray, locked tag if Pro expires; uncollected variants are not added to My Tags.
- After first check-in near a city with multiple variants, an entitled Pro user can choose which variant to receive. Repeat check-ins on a new trip still record a visit without awarding another tag. The check-in repository validates the variant and entitlement before issuing the artwork.

## Globe

The Globe is the second of four tabs. Next stops shows uncollected official cities and distance when location is available, without asking for location permission on first view. Selecting a suggestion focuses and zooms the Globe. Continent progress counts distinct official cities. Existing visited places remain available.

## Region grouping proposals (not implemented)

- **A · Continent chapters**: Collection is divided into continent chapters with visible city progress; Globe retains a world overview and summarizes collection by region. See `mockup-continent-chapters.png`.
- **B · Region filters and globe jumps**: Collection filters to a selected continent; Globe offers a quick jump to focus the corresponding part of the world. See `mockup-regional-filters.png`.

- **C · Passport pages**: One paper-style page per region, with official tags and tactile page navigation. The Globe follows the selected region. See `mockup-C.png`.

`mockup-A.png`, `mockup-B.png`, and `mockup-C.png` are side-by-side simulator captures of the native Collection (left) and Globe (right) concepts. They use the real bundled type, tag artwork and SceneKit globe. Debug runs only: pass `--region-concept a collection` (or use `b` / `c` and `globe`) to launch an isolated concept. Its Tokyo ownership is sample data. The earlier HTML mockups are retained as references. Production grouping remains unchanged pending approval.

## Count consistency

`02-globe-next-stops.png` is an empty-collection screenshot: Tokyo is present in Next stops and Asia is 0/5. `09-globe-with-location.png` is the one-tag screenshot: Tokyo is no longer in Next stops and Asia is 1/5. In the same simulator store, without changing trips between captures, `15-same-store-collection.png` shows the Tokyo Blush tag and `16-same-store-globe.png` shows Asia 1/5 and Tokyo in Visited Places. Both surfaces use `TravelTag.collected(in:)`; Globe counts distinct saved city codes within each continent. No tally bug was reproduced or changed.

## Compatibility

- SwiftData uses the same default store and model entities; the schema helper name changed but not the schema.
- The historical backup UTI `app.roamio.backup` and extension `.roamiobackup` are unchanged.
- App bundle ID and StoreKit identifiers stay under `com.chenenmei.lugglyph`.
- The only former-name strings in the current source and asset text are the backup compatibility references in `BackupDocument.swift`, `Info.plist`, and the README. Historical deliveries and raster design reference images were not edited.

## Verification and screenshots

**Latest Globe layout.** In Next stops, the official tag, city, country and available distance are now centered, with the tag enlarged from 49 pt to 76 pt (96 pt at accessibility sizes). The wider cards leave part of the next card visible; at AX5 a single card takes most of the width. The discovery carousel intentionally retains the official default artwork in color as a preview of where to go; it only includes uncollected cities. Collection still uses gray for uncollected artwork and gates Pro variants as before. Visited Places now centers incomplete rows at their existing tag size. The Collection grid was already centered and did not need layout changes.

| Latest iPhone SE evidence (375 pt) | File |
| --- | --- |
| Next stops before and after, same one-tag state with simulated location | `25-next-stops-before-after.png` |
| Updated Next stops at default size | `23-next-stops-centered-375pt.png` |
| Updated Next stops at AX5 | `24-next-stops-centered-ax5.png` |
| Centered Tokyo in Visited Places | `26-visited-places-centered.png` |

The earlier Globe screenshots below are retained as historical evidence. The AX5 carousel labels were checked on the Paris card; the separate Globe stats strip still wraps “Countries” at AX5 and was not changed by this card layout update.

Built `Lugglyph.xcworkspace` from the extracted ZIP in a path containing spaces using the included Pods, without reinstalling. The final repack includes the report update; project files are unchanged from the verified extraction.

| Check | Result |
| --- | --- |
| iPhone SE simulator Debug | `** BUILD SUCCEEDED **` |
| Generic iOS device Release, no signing | `** BUILD SUCCEEDED **` (AMap vendor debug-object path warnings) |
| Standalone LogicTests (128 checks) | `ALL PASSED` |
| SwiftData integration (163 checks) | `ALL PASSED` |

| Simulator state | Evidence |
| --- | --- |
| All Tags, 375 pt, non-Pro: free Tokyo in color, Pro variants locked and gray, four tabs | `11-all-tags-non-pro.png` |
| My Tags, non-Pro: only the collected Tokyo variant | `13-my-tags-non-pro.png` |
| Empty My Tags with suitcase | `14-my-tags-empty.png` |
| Paywall reached from tapping locked Tokyo Blue | `12-locked-tag-paywall.png` |
| AX5 library menu, header and four tabs | `10-all-tags-ax5.png` |
| Globe destination suggestions, focused place and continent progress | `02-globe-next-stops.png`, `03-globe-next-stop-focused.png`, `09-globe-with-location.png` |
| Same-store Collection and Globe consistency | `15-same-store-collection.png`, `16-same-store-globe.png` |
| Non-Pro Tokyo check-in award | `17-non-pro-tokyo-check-in.png` |
| Tab bar scrub from Trips to Settings; all four tabs exercised | `18-tabbar-scrub-settings.png` |
| Globe and Collection at AX5 | `19-globe-ax5.png`, `20-collection-ax5.png` |

Earlier Collection screenshots 01 and 04–08 predate the library switch and entitlement enforcement. The non-Pro Tokyo check-in was exercised on a fresh fixture using simulated Tokyo GPS; the persisted tag was `TYO / tokyo`. The simulator data was restored after testing. A local StoreKit purchase and entitled check-in UI were not verified: the booted test SE was not selectable in the Xcode GUI destination picker, and opening the workspace hit disk pressure during indexing. The Pro award path passed the existing SwiftData integration test. VoiceOver speech, haptic hardware feedback, landscape/tablet layouts and signed-device behavior were not tested.

The ZIP contains private local map configuration. It is absent from the focused diff, report, and validation logs; do not publish the ZIP publicly.
