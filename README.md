# PartyBeacons — Ashita v4

Draws a bright cyan marker above each **nearby, loaded party member**. Markers are rendered in the foreground, so they remain visible when the character model is behind terrain or other geometry.

## Install

1. Extract the `partybeacons` folder into `Ashita/addons/`.
2. In-game, run: `/addon load partybeacons`
3. To load automatically, add `/addon load partybeacons` to your Ashita startup script.

## Commands

- `/pb` — toggle markers
- `/pb on` / `/pb off`
- `/pb names` — toggle names
- `/pb size 1.5` — marker scale (`0.5`–`3`)
- `/pb help`

## Limits

FFXI only creates local entities for players close enough to your client. Party members in another zone—or far enough away that their entity is not loaded—cannot receive a world-space marker. This addon does not send data, automate movement, or modify packets.

Target: Ashita v4.16.
