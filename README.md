# PartyBeacons — Ashita v4

Party-only world-space markers for nearby, loaded party members. The normal marker is translucent neon magenta-purple and renders in the foreground, so it remains visible when a character model is hidden behind terrain or geometry.

## Install

1. Extract `partybeacons` into `Ashita/addons/`.
2. Run `/addon load partybeacons` in game.
3. Add that command to your Ashita startup script if you want automatic loading.

Settings persist per character through Ashita's `settings` library under `config/addons/`.

## Display behavior

- Marker height adjusts by character race.
- Names appear only when the member is at least the configured `namedistance` away.
- Low-HP members turn red. `flash` controls only the pulse animation; the warning remains when flashing is disabled.
- Resting members use a bobbing cyan marker with `Zzz`.
- WHM-relevant debuffs appear on the right, prioritized by urgency.
- Tracked maintenance buffs appear on the left: Haste, Regen, Refresh, Protect, Shell, Stoneskin, Blink, Aquaveil, Invisible, Sneak, and Deodorize.
- At 1000+ TP, a badge shows the actual displayed TP percentage with a gold → orange → magenta-red gradient through 3000 TP.

## Commands

- `/pb` or `/pb toggle` — toggle all markers
- `/pb on|off`
- `/pb status` — print every current setting
- `/pb reset` — restore defaults
- `/pb help`

Boolean settings accept `on`, `off`, or `toggle`:

- `/pb names on|off|toggle`
- `/pb flash on|off|toggle`
- `/pb resting on|off|toggle`
- `/pb debuffs on|off|toggle`
- `/pb buffs on|off|toggle`
- `/pb tp on|off|toggle`

Numeric settings:

- `/pb size 0.5-3`
- `/pb height 0-10`
- `/pb namesize 0.75-3`
- `/pb namedistance 0-50`
- `/pb lowhp 1-100`

Invalid and unknown commands report an error and never toggle the addon as a side effect.

## Limits

FFXI only creates local entities for players close enough to the client. Party members in another zone—or beyond entity-loading range—cannot receive a marker.

Party status packets provide effect IDs but not remaining durations, so PartyBeacons cannot truthfully show expiry countdowns for other members. Status badges update four times per second; marker projection and animation render every frame.

This addon does not automate actions, movement, targeting, or packet injection. It intentionally does not add off-screen radar arrows.

Target: Ashita v4.16.
