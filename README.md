# PartyBeacons — Ashita v4

Party-only world-space markers for nearby, loaded party members. PartyBeacons is passive: it does not target, move, cast, inject packets, or provide off-screen radar.

## Preview

### Status gallery

The built-in `/pb test` gallery demonstrates normal, targeted, resting, orange-HP, critical-HP, Weakness, Utsusemi-shadow, and KO states:

![PartyBeacons animated status gallery](images/partybeacons.gif)

### Live combat

PartyBeacons in combat, showing party-member markers, Utsusemi counts, maintenance buffs, debuffs, and TP readiness:

![PartyBeacons markers and status badges during combat](images/Screenshot_20260718_233805.png)

## Install

1. Extract `partybeacons` into `Ashita/addons/`.
2. Run `/addon load partybeacons`.
3. Add `/addon load partybeacons` to the custom addon section of the Ashita startup script if desired.

To upgrade an existing copy, replace the entire `partybeacons` directory and run:

```text
/addon reload partybeacons
```

Settings persist per character through Ashita's stock `settings` library under `config/addons/`. Existing settings are retained; new settings receive safe defaults.

> **Addon-policy note:** v2.4 is not currently listed on HorizonXI's approved-addon page. Public hosting and Community Team review are required before live use.

## Display behavior

- Race-adjusted marker placement above nearby party members.
- Configurable name labels and name-display distance.
- Amber warning from 31–50% HP with a slow, shallow pulse; red warning at 1–30% HP keeps the faster, stronger flash.
- Disabling `flash` stops both HP animations without removing their amber/red warning colors.
- **KO override:** a dark marker and prominent `KO` badge supersede resting, TP, buffs, and debuffs.
- Resting members receive a bobbing cyan marker without `Zzz` text, avoiding confusion with Sleep.
- WHM-relevant debuffs appear on the right. **Doom now has first priority and a pulsing border.**
- Maintenance buffs appear on the left: Haste, Regen, Refresh, Protect, Shell, Stoneskin, Blink, Aquaveil, Invisible, Sneak, and Deodorize.
- Optional Bard-song rows show up to two simultaneous song slots as `♪1` and `♪2`, using effect shorthand and song-family colors instead of spell names.
- At 1000+ TP, a badge shows TP percentage with a gold → orange → magenta-red gradient.
- Utsusemi displays a compact `UTSU 1`, `UTSU 2`, `UTSU 3`, or `UTSU 4+` badge beside the marker as shadows are consumed.
- Raised players under Weakness receive a light corpse-gray marker; current red/orange HP warnings still take visual priority.
- The currently targeted party member receives a configurable outer ring.
- Markers stop at `maxdistance` and can fade smoothly over the final 30% of that range.
- Optional resolution-aware scaling uses 1080p viewport height as the baseline, clamped to avoid absurd sizing.

## Graphical configuration

```text
/pb config
```

The window controls visibility, marker/name scale, height, name and maximum distances, red/orange HP thresholds, opacity, autoscaling, fading, KO/target behavior, status displays, and marker/resting/KO/target/Weakness colors. Changes save immediately.

## Commands

```text
/pb on|off|toggle
/pb config
/pb test on|off|toggle
/pb status
/pb reload
/pb reset
/pb help
```

Boolean settings accept `on`, `off`, or `toggle`:

```text
/pb names on|off|toggle
/pb flash on|off|toggle
/pb resting on|off|toggle
/pb debuffs on|off|toggle
/pb buffs on|off|toggle
/pb songs on|off|toggle
/pb tp on|off|toggle
/pb shadows on|off|toggle
/pb weakness on|off|toggle
/pb ko on|off|toggle
/pb target on|off|toggle
/pb fade on|off|toggle
/pb autoscale on|off|toggle
```

Numeric settings:

```text
/pb size 0.5-3
/pb height 0-10
/pb namesize 0.75-3
/pb namedistance 0-50
/pb lowhp 1-100
/pb orangehp 1-100
/pb maxdistance 1-100
/pb opacity 10-100
```

Color settings use decimal RGB channels:

```text
/pb color R G B
/pb restcolor R G B
/pb kocolor R G B
/pb targetcolor R G B
/pb weakcolor R G B
```

Invalid and unknown commands report an error and never toggle the addon as a side effect.

## Safe visual test mode

`/pb test` toggles a synthetic, screen-space gallery containing normal, targeted, resting, orange-HP, red low-HP with Doom/Sleep, Weakness, Utsusemi shadows, and KO examples. It uses the current sizes, colors, opacity, name visibility, and autoscaling, so the complete presentation can be tested while solo.

The gallery does not enumerate, inspect, or mark non-party players. Production world-space markers remain party-only; this preserves the addon's stated boundary instead of disguising non-party tracking as debugging.

## Position-read safety

Accurate actor placement uses three named, read-only actor-origin offsets. Every result is checked for failed reads, NaN, and absurd coordinates. If those offsets become stale, PartyBeacons falls back to Ashita's entity `LocalPosition` and prints one warning rather than failing every frame. If neither source is safe, only the affected marker is skipped.

## Limits

FFXI creates local entities only for players close enough to the client. Party members in another zone—or beyond entity-loading range—cannot receive a marker.

Party status packets provide effect IDs but not trustworthy remaining durations, so PartyBeacons does not fabricate expiry countdowns. Status badges refresh four times per second; projection and animation render each frame.

Target highlighting is visual only. PartyBeacons never changes the selected target.

Alliance support is intentionally deferred: 17 foreground beacons need separate clutter and status-availability testing.

## Compatibility and verification

Developed against the APIs and annotations in the public Ashita v4 repository at commit `2e4b9c8` (2026-06-15), following release `v4.3.1.1` (2026-06-04). HorizonXI may bundle a different build. Static Lua compilation and package integrity are checked before release; live KO, target, fading, configuration-window, and fallback behavior must still be verified in the user's current HorizonXI/Ashita runtime.

## Changelog

### 2.4.0

- Added the field-tested two-slot Bard-song display with effect labels, distinct song-family colors, and font-independent vector music notes.

### 2.4.0-test2

- Replaced the unsupported Unicode music-note glyph with a font-independent vector note after Ashita rendered it as `?` in the live screenshot.

### 2.4.0-test1

- Added opt-in `/pb songs on|off|toggle`, default off.
- Added two numbered Bard-song rows using effect labels instead of spell names.
- Kept song data party-status-only; no cast parsing or fabricated durations.
- Added two-song combinations to the synthetic `/pb test` gallery.

### 2.3.5

- Prevented stale party target indices from attaching an out-of-zone member's marker and status badges to an unrelated local entity.

### 2.3.4

- Changed the default Weakness marker from lavender to the field-tested light gray (`RGB 150, 150, 165`).
- Added the animated status gallery and live-combat screenshot to the GitHub README.

### 2.3.3

- Added exact Utsusemi shadow badges for the party-visible Copy Image states: 1, 2, 3, and 4+.
- Added a violet-gray marker state for death Weakness.
- Added independent shadow/weakness toggles and a configurable Weakness color.
- Preserved red/orange HP warnings as higher-priority marker colors.
- Added Weakness and Utsusemi examples to `/pb test`.

### 2.3.2

- Added a configurable orange HP warning threshold, defaulting to 50%.
- Added a slower, shallower amber pulse between the red and healthy ranges.
- Preserved the existing fast red warning at 30% and below.
- Added the orange state to `/pb test`.

### 2.3.1

- Added `/pb test on|off|toggle`, a synthetic visual gallery usable while solo.
- Preserved the party-only world-marker boundary; test mode does not inspect non-party entities.

### 2.3.0

- Added KO marker and command.
- Added `/pb config` graphical settings window.
- Added maximum distance and smooth distance fading.
- Added targeted-party-member highlight.
- Added custom primary colors and global opacity controls.
- Added `/pb reload`.
- Moved Doom ahead of Sleep and gave it a pulsing border.
- Added viewport-height autoscaling.
- Replaced character-count text centering with ImGui text measurement when available.
- Named and guarded actor-position offsets, with a safe entity-position fallback and one-time warnings.

### 2.2.4

- Removed the resting `Zzz` label while preserving the cyan bobbing resting treatment.

## License

MIT. See `LICENSE`.
