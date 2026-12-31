# Spatial intelligence

Rooms, then a flat map, then perhaps 3D, then perhaps AR. Each stage has to be useful alone and has to earn the next.

**Why so careful:** user reviews ask for rooms. For maps, only two small requests were found ([HortusFox](https://github.com/danielbrendel/hortusfox-web/issues/459), [Plant-it](https://github.com/MDeLuise/plant-it/issues/315)), and none for 3D or AR. See [COMPETITOR_RESEARCH.md](COMPETITOR_RESEARCH.md).

## Stages

| Stage | Value to the user | Phase | Effort | Condition to start |
|---|---|---|---|---|
| 0. Spaces with a walking order | Care by room, less walking | MVP | Small | None |
| 1. 2D map | See what needs water and where | 4 | Medium | The MVP is in daily use |
| 1b. QR labels | Point the camera at a pot, open the plant | 3 or 4 | Small | None |
| 2. 3D view | Nicer overview, light through the day | 4, optional | Large | People use the 2D map, and a test shows a task gets faster |
| 3. Camera suggests which plant this is | No label needed | 4, optional | Large | The 8-week test succeeds |
| 4. Labels floating over plants (AR) | Hands-free overview | 4 or later | Very large | Stage 3 works and the AR room test succeeds |

## Stage 0: spaces (MVP)

Spaces have a kind (indoor, covered, outdoor), a light level and an order. The order is the route through the home, and the care round follows it. This already gives the planner everything it needs. **It does not need distances in metres.**

## Stage 1: 2D map

- A canvas in plain Flutter: `CustomPainter`, `InteractiveViewer` and draggable markers. No extra package.
- Start from an empty rectangle, a simple outline drawn by dragging corners, or a photo or floor plan as background.
- Windows can be marked, with a compass direction. That later helps with light advice.
- A marker shows the plant's picture and one state: needs care today, soon, or fine. Colour is never the only sign.
- Tapping opens a small card with "Watered" and "Open plant".
- Every map has the same content as a list, for screen readers and small phones.

Data: `space_maps` and `placements` in metres from one corner, with a height that stays 0 for now. See [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md).

**Accepted when** a person can draw a balcony and place ten plants in under three minutes, and can find a thirsty plant faster than in the list.

## Stage 2: 3D

| Option | Android and iOS | Licence, cost | State | Verdict |
|---|---|---|---|---|
| [thermion](https://pub.dev/packages/thermion_flutter) (Filament) | Both | Apache-2.0 | 0.9.0, active | Test first |
| [Three.js](https://threejs.org) in a [WebView](https://pub.dev/packages/webview_flutter) | Both | MIT | Mature, but two worlds to connect | Test second |
| [flutter_scene](https://pub.dev/packages/flutter_scene) | Both | MIT | Depends on an [early preview](https://raw.githubusercontent.com/flutter/flutter/master/docs/engine/impeller/Flutter-GPU.md) | Watch |
| [Unity](https://unity.com/products/pricing-updates) | Both | Proprietary, free under $200,000 | [Embedding keeps Unity in memory](https://pub.dev/packages/flutter_embed_unity) | No. Conflicts with an open, light app |

3D uses the same placements as the 2D map, with simple pot shapes. Realistic models of each plant are not planned.

**Test:** one room with 20 pots on a low-cost Android phone. Stop below 30 frames a second, or if no task becomes faster than on the 2D map.

## Stage 3: which plant is this?

1. QR label: exact, offline, works from day one.
2. Later: a photo gives up to three suggestions, ranked by picture, current room and species. The user taps the right one, and that photo becomes a new reference.
3. The user chooses the room. The app does not guess the position inside a home, because GPS is too coarse indoors.

Reference pictures and their vectors stay on the phone. They are left out of exports unless the user includes them.

## Stage 4: AR

| Technology | Fact | Consequence |
|---|---|---|
| ARCore Cloud Anchors | [Need the internet](https://developers.google.com/ar/develop/cloud-anchors), [store a 3D map of the room's features at Google](https://developers.google.com/ar/develop/java/cloud-anchors/persistence) and [require a notice](https://developers.google.com/ar/develop/privacy-requirements?hl=en) | Conflicts with local-first. Not used |
| ARKit world map | On the phone. [Less likely to work when light or surroundings change](https://developer.apple.com/documentation/arkit/managing-session-life-cycle-and-tracking-quality.md) | Plants and daylight change both |
| Android Depth | [Over 85% of active ARCore devices](https://developers.google.com/ar/devices) | Usable for placing things |
| Android Scene Semantics | [Outdoor only](https://developers.google.com/ar/develop/scene-semantics) | No use indoors |
| RoomPlan | [Needs LiDAR](https://developer.apple.com/documentation/roomplan/roomcapturesession.md) | Few iPhones. Optional import at most |
| WebXR | [Not in iOS Safari](https://github.com/Fyrd/caniuse/blob/main/features-json/webxr.json), [not in Android WebView](https://github.com/mdn/browser-compat-data/blob/main/api/XRSystem.json) | Ruled out |
| Flutter AR packages | [Original one unmaintained since 2022](https://pub.dev/packages/ar_flutter_plugin). Forks are experimental. [`arkit_plugin`](https://pub.dev/packages/arkit_plugin) is iOS only | A small native module would be needed for each system |

Realistic AR for this project is **temporary**: the user opens the camera, scans one label or confirms one plant, and labels float over plants while the camera is open. Nothing about the position is kept. This avoids anchors, cloud storage and wrong labels after a pot has moved.

Without a Mac, ARKit code cannot be debugged in practice. AR would start on Android only, and the app would say so.

## Privacy and battery

- Maps, photos and vectors describe the inside of a home. They are treated like photos: on the phone, encrypted in backups, never in crash reports.
- The camera is on only while its page is visible, with a time limit when nothing moves.
- No trustworthy battery figures for ARCore were found. Any AR test must measure battery use over 10 minutes.
