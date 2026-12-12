# Wild Dice responsive and adaptive UI audit

**Date:** 12 December 2026  
**Scope:** audit only; no production code, rules, assets, or gameplay changes.  
**Outcome:** **FAIL** for the proposed zero-overflow and readable-text criteria. Universal device support and a minimum supported viewport cannot be established from the available evidence.

## Executive summary

The audit recorded main-menu overflows on narrow phones, landscape layouts, and some desktop-sized logical viewports. The create-game round controls overflow horizontally at narrow widths. With a six-player extreme-content fixture, the lobby overflowed at 280 logical pixels and final-results list tiles failed to lay out at that width. The challenge card scales its entire content down substantially for a long description: in an isolated 320 × 568 test its text subtree was transformed to 0.589 at text scale 1.0 and 0.310 at text scale 1.7. These are objective layout measurements, not assessments of the visual style.

The app has useful adaptive building blocks, including `SafeArea`, scroll views on several forms, maximum-width constraints, square illustrations, and compact/short-height branches. These are not applied consistently: the main menu uses a non-scrolling vertical column, the round selector has fixed-height text rows, and the challenge card uses `FittedBox` on the entire composition. A passing widget test or absence of a logged exception does not prove that controls are readable, visible, or visually well proportioned.

## Method and evidence

- **Static inspection:** application routes, pages, responsive calculations, reusable buttons, challenge card, roulette, voting, leaderboards, and existing tests.
- **Automated layout sweep:** [`test/responsive_audit_test.dart`](../test/responsive_audit_test.dart), eight screen fixtures × 40 logical sizes at DPR 1 and text scale 1, plus five simulated DPR/text-scale/inset variants per screen. Fixtures use mock services, a host, six players, long names and six-digit scores. They do not connect to Firebase. Captured records are in [`responsive-audit-output.txt`](responsive-audit-output.txt).
- **Card measurement:** isolated `ChallengeCard`, a roughly 220-character description and long title, in three viewports at text scales 1 and 1.7. `effectiveTransform` records the rendered text subtree's 2D transform; it does not measure optical readability on a physical screen.
- **Existing suite:** 112 Flutter tests passed, including the audit harness. **The harness deliberately intercepts and records Flutter layout errors instead of failing its tests**, so its passing status is not a pass for the audited screens. Raw full-suite output: [`responsive-audit-full-tests.txt`](responsive-audit-full-tests.txt). `flutter analyze` reported no issues.
- **Visual screenshots:** an attempted test-render capture failed to load Baloo 2 from Google Fonts in the test environment and did not render the artwork faithfully. It was not retained as evidence. Therefore visual composition, real typography and asset fidelity are **NOT TESTED**, not passed.
- Run the instrumentation with `flutter test test/responsive_audit_test.dart --reporter expanded`; records beginning `AUDIT` identify reported exceptions, `AUDIT_VARIANT` identifies simulated variants, and `AUDIT_METRIC` contains scale measurements. The harness is diagnostic, not a substitute for assertions or visual review.

The test environment's font loading and default test font can affect measured text width and overflow magnitude. Reproduce the findings using the actual bundled/loaded font on a device before treating a pixel count as exact for production.

## Audited inventory and status

| Screen or component | Assessment | Evidence and limits |
|---|---|---|
| Main menu, nickname input, menu actions | **FAIL** | Static inspection and viewport sweep; see R1. The input's real keyboard and focus behavior were not exercised. |
| Avatar selection sheet | **PARTIALLY VERIFIED** | Existing widget test opens/selects an avatar; sheet uses `FractionallySizedBox` at 62% height and a `LayoutBuilder`. No matrix, long labels, real safe area or visual review. |
| Create game, rounds and confirmation | **FAIL** | Static inspection and sweep; see R2. Configuration is part of this screen. |
| Join game, game-code input and errors | **PARTIALLY VERIFIED** | No reported initial-layout exception in the sweep; scroll view inspected. Error/loading states and real keyboard were not swept. |
| Lobby, player rows, host action and custom button | **FAIL** | Six-player fixture at 280 px and large-text variant; see R3. Other player counts and actual multiplayer not verified. |
| Custom Challenges form, list and warning | **PARTIALLY VERIFIED** | Empty form initial layout had no logged exception in the sweep; existing tests exercise creation warning and a small-phone case. Many entries, editing, long text and dialog under keyboard were not matrix-tested. |
| Player roulette and reveal | **PARTIALLY VERIFIED** | Initial frame with six normal-mode participants swept; an inset/text-scale combination overflowed. Full spin, reveal, avatars, modes and actual orientation changes were not verified visually. |
| Category roulette, central die, pointer | **NOT TESTED / NOT PRESENT** | No independent category-selection roulette was identified in the active flow. Dice and pointer asset constants exist, but the active wheel composition inspected uses artwork and orbiting avatars; do not infer an active die or pointer from asset presence. |
| Normal, Wild, PvP challenge cards | **FAIL** for long-text readability | The isolated normal card scale measurement shows R4. Existing tests inspect some image and PvP-role behavior; all categories, image fidelity and real visual readability were not comprehensively verified. |
| Normal/Wild and PvP voting | **PARTIALLY VERIFIED** | Existing `voting_panel_test.dart` includes PvP name and small-phone tests. The audit sweep's gameplay fixture uses an empty voting stream, so it only covers the initial/loading path, not every voting layout. |
| Score animation and intermediate leaderboard | **PARTIALLY VERIFIED** | Existing widget tests cover selected animation/leaderboard behavior; no complete viewport × state × player-count matrix or screenshot inspection. |
| Final results, scores and actions | **FAIL** | Six-player extreme fixture fails at 280 px; large-text variant also overflows. See R5. |
| Play Again / rematch | **NOT PRESENT** | Current results page has `NUEVA PARTIDA` and menu actions; no rematch flow was identified. It cannot be assessed as an existing screen. |
| Loading, empty, error, dialogs, transitions | **PARTIALLY VERIFIED** | Some existing tests cover loading, lobby error, empty custom list, warning, and navigation. The sweep does not cover every state or transition. No screenshots. |

## Viewport matrix

The diagnostic sweep rendered each of the eight fixtures at all of the following **logical** dimensions. This is a layout sweep, not verification on the corresponding devices or displays:

- Small: 280 × 480, 280 × 600, 320 × 568, 320 × 640, 360 × 640.
- Phones: 360 × 800, 375 × 667, 375 × 812, 390 × 844, 393 × 852, 412 × 915, 430 × 932, 440 × 956.
- Landscape: 640 × 360, 667 × 375, 844 × 390, 915 × 412.
- Tablets/foldables: 600 × 960, 768 × 1024, 800 × 1280, 1024 × 1366, 1024 × 768, 1366 × 1024.
- Desktop: 640 × 480, 800 × 600, 1280 × 720, 1366 × 768, 1440 × 900, 1536 × 864, 1920 × 1080, 2560 × 1440, 2560 × 1080, 3440 × 1440, 3840 × 2160, 5120 × 1440. The repeated 1024 × 768 is listed above once.
- Additional breakpoint/extreme samples: 319 × 699, 320 × 700, 390 × 649, 390 × 650, 1200 × 300.

Additional synthetic variants: 320 × 568 at DPR 2 and scale 1; 390 × 844 at DPR 3 and scale 1.5; 320 × 568 at DPR 1 and scale 2; 390 × 844 with a 300 px bottom inset; 844 × 390 with scale 1.5 and a 200 px bottom inset. All five also use simulated top/bottom padding of 24/20 px. These `MediaQuery` overrides do not open a real keyboard or reproduce a device's full window behavior.

The sweep renders a fresh screen for each size. It does **not** test changing a live screen's size, zoom, orientation, or game state. `AUDIT` lines list cases where the harness observed an exception; unlisted cases are **PARTIALLY VERIFIED**, not visually or functionally passed. The isolated error list is in the output artifact.

## Findings and remediation

### R1 — Main menu overflows on short viewports — **Critical**

**Evidence:** in the default sweep, bottom overflows were reported at 280 × 480 (94 px), 320 × 568 (6 px), 640 × 360 (214 px), 667 × 375 (199 px), 844 × 390 (184 px), 915 × 412 (162 px), 640 × 480 (94 px), 1280 × 720 (64 px), 1024 × 768 and 1366 × 768 (16 px), 320 × 700 (84 px), and 1200 × 300 (274 px). Simulated padding and keyboard insets produced further failures, including 390 × 844 with a 300 px bottom inset (284 px). Source: [`main_menu_page.dart:71`](../lib/features/main_menu/presentation/pages/main_menu_page.dart#L71), particularly the non-scrolling column at lines 82–152.

**Reproduce:** run the audit test, inspect `AUDIT|menu` records, or render the main menu at 640 × 360. The bottom overflow can obscure or clip essential menu actions. **Recommended:** retain the same assets and button styles while making the content vertically scrollable or using a bounded compact composition driven by available safe height; account for keyboard insets and verify actions remain reachable.

### R2 — Round-selection buttons overflow on narrow create-game screens — **High**

**Evidence:** right overflows were reported for 280 × 480/600, 320 × 568/640, 319 × 699, and 320 × 700. At 320 × 568, the reported right overflows were 21 and 16 px. At 320 × 568 with text scale 2, the report reached 190 px. Source: [`create_game_page.dart:77`](../lib/features/create_game/presentation/pages/create_game_page.dart#L77) and its button row near line 271.

**Reproduce:** render Create Game at 320 × 568; repeat at text scale 2. **Recommended:** constrain and flex the button's internal label/check layout and adapt text wrapping or scaling within reasonable accessibility limits, retaining the current button dimensions, palette and typography.

### R3 — Lobby rows overflow with constrained height or large text — **High**

**Evidence:** the six-player fixture reported an 8 px bottom overflow at 280 × 480 and 280 × 600. At 320 × 568 with text scale 2 and simulated insets, it reported 200 px. The fixture uses deliberately long nicknames; the main-menu nickname field limits input to 20 characters, so verify realistic maximum names separately. Source: [`game_lobby_page.dart:474`](../lib/features/game_lobby/presentation/pages/game_lobby_page.dart#L474).

**Reproduce:** render the lobby with several players at these sizes and enable large text. **Recommended:** let each row grow or use a responsive bounded title layout while preserving avatar and card styling; retain scrolling for a long player list.

### R4 — Long challenge content becomes very small — **High**

**Evidence:** the entire card is inside `FittedBox(scaleDown)` at [`challenge_card.dart:75`](../lib/features/challenges/presentation/widgets/challenge_card.dart#L75); a square illustration precedes the description. At 320 × 568 the measured text transform was **0.589** at scale 1 and **0.310** at scale 1.7. At 390 × 844 it was 0.552 and 0.287, respectively; the card itself is capped at 440 logical px high. The description's nominal compact size is 14 px, so at 320 × 568 the scale-1 case is approximately 8.2 logical px after the transform, subject to font and renderer differences. The existing long-text test checks fit rather than a minimum rendered type size.

**Reproduce:** run the card measurement in the audit test with the long description; inspect `AUDIT_METRIC`. **Recommended:** preserve the card's appearance and image proportions but give text a readable minimum size, reducing illustration space or allowing bounded scrolling where necessary. Test 250-character custom text, official descriptions, PvP roles and accessibility settings on actual devices.

### R5 — Final standings can fail layout on narrow viewports — **High**

**Evidence:** 280 × 480 and 280 × 600 reported `Trailing widget consumes the entire tile width` with the six-player, six-digit-score fixture, followed by layout assertions. At 320 × 568, text scale 2 and simulated insets, the results column reported 66 px bottom overflow. Source: [`leaderboard.dart:221`](../lib/features/game_lobby/presentation/widgets/leaderboard.dart#L221) and [`game_finished_page.dart:44`](../lib/features/game_lobby/presentation/pages/game_finished_page.dart#L44).

**Reproduce:** show six players with long names and 123456-point scores at 280 px width; also test 320 × 568 at scale 2. The fixture is an intentionally extreme content case, not a claim about a tested maximum score or player count. **Recommended:** reserve bounded space for scores and let name/score content flex or wrap; allow the results body to scroll when vertical space is insufficient, without changing colors or actions.

### R6 — Roulette under combined short height and large insets — **Medium**

**Evidence:** at 844 × 390, text scale 1.5, simulated 24/20 px padding and 200 px bottom inset, the initial roulette fixture reported a 33 px bottom overflow. A keyboard is not normally expected on the roulette, so this is a stress case rather than proof of a normal-device failure. Source: [`round_selection_page.dart:617`](../lib/features/game_lobby/presentation/pages/round_selection_page.dart#L617).

**Recommended:** verify with actual split-screen/system insets and provide a constrained or scrollable fallback only if the combination is supported. Preserve orbit geometry and animation timing.

## Platform and accessibility verification

| Environment or behavior | Status |
|---|---|
| Flutter widget tests in the local test runner | **PARTIALLY VERIFIED**: viewport and synthetic inset tests above; no visual acceptance. |
| Android/iOS phone, tablet, iPad and foldable | **NOT TESTED**: no emulator, simulator or real device used. Logical sizes alone do not establish device support. |
| Desktop/mobile web, laptop, QHD, 4K and ultrawide | **NOT TESTED** as platforms: only simulated logical viewport sizes were rendered in widget tests. Browser zoom, OS scaling and browser controls were not exercised. |
| Actual DPR and display scaling | **PARTIALLY VERIFIED**: DPR 2 and 3 are simulated only in the listed combinations. |
| Notches, cutouts, navigation bars | **PARTIALLY VERIFIED**: only synthetic `MediaQuery` padding; no actual cutout or system UI. |
| Keyboard, focus and input | **PARTIALLY VERIFIED**: bottom insets simulated; no real keyboard, focus traversal or submission interaction under an inset. |
| Large accessibility text | **FAIL** for reported overflow/scaling cases; other combinations remain unverified. |
| Live resize, orientation changes during play | **NOT TESTED**: fixtures were rebuilt at each size, not resized while a game or animation was active. |
| Screen-reader semantics, minimum tap targets, contrast | **NOT TESTED** comprehensively. |
| Actual Firebase, multiplayer state and cleanup | **NOT TESTED**; mock services were used. No production data was modified. |

## Minimum viewport and acceptance criteria

No defensible minimum supported viewport can currently be declared. Failures occur at 320 × 568 and, because layout also depends on height and breakpoints, at 1280 × 720 and 1366 × 768. A single width threshold would be misleading. Establish a supported envelope only after fixes and tests covering actual text, insets, orientation and interactions.

Zero overflows, readable typography, accessible essential controls and no critical/high issues are **FAIL** based on R1–R5. No image distortion, safe-area correctness, keyboard handling, natural proportions, dynamic resizing and visual identity across platforms are **PARTIALLY VERIFIED or NOT TESTED**; no universal compatibility claim is justified.

## Prioritized follow-up

1. Fix and verify main-menu reachability at short heights and keyboard insets (R1).
2. Fix create-game button rows and lobby/results constraints under narrow widths and large text (R2, R3, R5).
3. Give long challenge content a measurable minimum readable text size without changing its visual style (R4).
4. Verify roulette geometry, animation, compact landscape and insets on real layouts (R6).
5. Add assertions for reachable controls, text bounds and minimum effective font size; introduce reliable golden/screenshot coverage with bundled fonts and assets. Test 20-character names, large scores, one and many players, all categories, loading/errors and custom descriptions.
6. Exercise actual Android/iOS devices or emulators and browsers with live resize, zoom, keyboard, cutouts, text scaling and orientation changes during a mocked and then controlled multiplayer session. Preserve test fixtures and screenshots with explicit viewport, DPR, font and state metadata.
