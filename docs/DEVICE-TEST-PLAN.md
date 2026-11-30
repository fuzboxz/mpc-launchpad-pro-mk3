# Device test plan

Target: MPC 3.10.1.8 (build 38fdde70994), MPC Live III Gen2, Launchpad Pro MK3 in
Programmer mode.

Capture the journal while testing:

```sh
journalctl -u acvs -o cat --no-pager | grep LaunchpadProMK3
```

## 0. Load

1. Copy `LaunchpadProMK3.ini` + `LaunchpadProMK3.lua` to
   `/nvme/MPC Documents/Devices/LaunchpadProMK3/`.
2. Restart MPC (or reload the device list).
3. Expect: `aperture ok`, `clipProperties ok`, `loaded`.
4. The LPP3 surface should light: grid colours, scene row dim, track row dim, function
   buttons dim, top row mode buttons, left column transport.

## 1. Probe mode (verify the physical mapping)

1. Hold Shift (CC 90) and press the Novation logo (CC 99).
2. Expect: `probe mode true`; the logo lights cyan.
3. Press every pad and button once. Each press logs
   `PROBE note=.. cc=.. value=..` and lights the pressed control white.
4. Compare the log to `docs/MAPPING.md`. This resolves the open questions:
   - function buttons CC 1-8 vs track row CC 101-108
   - CC 30 existence
   - top row 8 vs 9 buttons
   - Shift = CC 90
5. Shift + logo again to exit probe mode.

## 2. Clip grid

1. Press the bottom-left pad (note 11). Expect `TriggerClip(0,7)` — the bottom row, not the top.
2. Press the top-left pad (note 81). Expect `TriggerClip(0,0)` — the top row.
3. Press a pad with no clip. Expect no launch (or MPC's empty-slot behaviour).
4. Shift + pad. Expect `SelectClip(col,7-padRow)` and no launch.
5. Watch the grid colours: stopped = dim, playing = bright, queued = blink.

## 3. Scene launch

1. Press right-column CC 89 (top). Expect `TriggerRow(0)` and the top scene launches.
2. Press right-column CC 19 (bottom). Expect `TriggerRow(7)` and the bottom scene launches.
3. Shift + CC 89/79/69. Expect `mode -> clip` / `mode -> step` / `mode -> track`.
4. Watch the scene button colour: green when playing, blink when queued.

## 4. Window scrolling

1. Press 91/92. Expect `MoveLeft(1)` / `MoveRight(1)` and the grid window moves.
2. Press 80/70. Expect `MoveUp(1)` / `MoveDown(1)`.
3. Shift + 91/92/80/70. Expect the move by 8.

## 4b. Chord (CC 95) — the keys page, ported from the Mini

| # | Step | Expected |
|---|------|----------|
| 4b.1 | Chord on a DRUM track | quadrant plays the kit plainly — no Pad Perform, no dialog, no screen change; journal `keys page: kit play (drum track)`; chord LED white while open |
| 4b.2 | Chord on a MELODIC track | Pad Perform chords; journal `pad perform chords (...)` + `pad perform dialog closed`; every other button stays live WHILE open |
| 4b.3 | Chord repeat / Note / Session / Q-Link from the keys page | leaves cleanly (`pad perform off` when we engaged it, Main screen, bindings restored, clip grid works) |
| 4b.4 | A dialog YOU open (New Project etc.) | never auto-closed by the script |

## 4c. Fixed length (CC 30)

1. Tap CC 30. Expect `fixed length: on` (writes `engine.SetUserSetting('fixedLengthRecording', 1)`);
   tap again. Expect `fixed length: off`. The button LED is green while fixed length recording
   is on, dim when off.
2. Hold CC 30 (>= 6 timer ticks, 50 ms each = ~300 ms). Expect the grid to become the
   record-option selector — four rows: row 2 (notes 61-68) clip record launch 0-3 (cyan),
   row 3 (notes 51-58) clip record to 0 = Overdub / 1 = Play (green), row 4 (notes 41-48)
   record arm 0-1 (magenta), row 5 (notes 31-38) new-clip default length 1-8 bars (orange,
   filled 1..N). The CC 30 LED is white while the selector is held.
3. Press notes 61-64 (row 2). Expect `record launch: 0` .. `record launch: 3`.
4. Press notes 51/52 (row 3). Expect `clip record to: 0` (Overdub) / `clip record to: 1` (Play).
5. Press notes 41/42 (row 4). Expect `record arm: 0` / `record arm: 1`.
6. Press a row-5 pad, e.g. note 33 (3 bars). Expect `fixed length bars: 3`; pressing any bar
   column also switches fixed length recording on (journal `fixed length: on`).
7. Release CC 30. Expect the selector to close and the clip grid to return.
8. Open a fader menu (CC 4-6), the tempo page (Shift + CC 7), the swing page (Shift + CC 8),
   the Q-Link page (CC 7) or the pads mode (CC 94), then hold CC 30: the selector must not
   override the open page/mode (the grid and pads stay with it).
9. Shift + CC 30. Expect `automation filter: cycled` — the Shift function is unchanged.
10. In the MPC's record dialog (record options on the hardware), confirm the values the
    script wrote are what the screen shows: record launch mode, clip record to
    (Overdub/Play), record arm mode, default new-clip length in bars — and that fixed
    length recording actually limits a recording to the set bar length.
11. The option LEDs are write-only mirrors (`engine.SetUserSetting` has no getter): after
    changing the settings on the MPC side they may need two presses to sync again.

## 5. Track functions

1. Hold CC 1 (record arm), press CC 101 (track 0). Expect `hold recArm`, then
   `SetRecArm(true) track 0`.
2. Hold CC 2 (mute), press CC 102 (track 1). Expect `hold mute`, then `SetMute(true) track 1`.
3. Hold CC 3 (solo), press CC 103 (track 2). Expect `hold solo`, then `SetSolo(true) track 2`.
4. Hold CC 8 (stop clip), press CC 104 (track 3). Expect `hold stopClip`, then
   `StopClipsOnTrack(3)`.
5. Press CC 101 without a held function. Expect `SelectTrack(0)`.
6. Shift + CC 1/2. Expect `Undo` / `Redo`.
7. Shift + CC 3. Expect `Metronome true/false`.
8. Scroll right (92), then hold CC 2 (mute) + press CC 101. Expect `SetMute(...) track 1`
   (the track now in the first grid column), not track 0.

## 5b. Track volume / pan / sends

1. Hold CC 4 (volume), press CC 101 (track 0). Expect `SelectTrack(0)` and
   `adjust volume track 0`. Release CC 4.
2. Press the bottom-left pad (note 11). Expect `Volume track 0 = 1.000`.
3. Press the top-left pad (note 81). Expect `Volume track 0 = 0.000`.
4. Press CC 80 (up). Expect `Volume track 0 = 0.125`; CC 70 (down) returns to 0.
5. Hold CC 5 (pan), press CC 102 (track 1). Press the pad in column 1, row 4
   (note 42). Expect `Pan track 1 = 0.571`.
6. Hold CC 6 (sends), press CC 103 (track 2). Press the pad in column 0, row 7
   (note 11). Expect `send 1`, `Send1 track 2 = 1.000`.
7. Press the pad in column 1, row 3 (note 52). Expect `send 2`,
   `Send2 track 2 = 0.429`.
8. Shift + CC 6. Expect `send 3`. Press the pad in column 2, row 7 (note 13).
   Expect `Send3 track 2 = 1.000`.
9. Press CC 101 without a held function. Expect `adjust off` and `SelectTrack(0)`.

## 6. Transport

1. Press 20. Expect `Play` and MPC plays; the play button lights green.
2. Press 10. Expect `Record` and MPC records; the record button lights red.
3. Press 20 again. Expect `Stop` and MPC stops (the script checks `IsPlaying`).

## 6b. Tempo / tap tempo / swing / quantize

1. Shift + CC 7. Expect `tempo page: <bpm> BPM` and the BPM digits on the grid.
2. Press CC 80/70. Expect the BPM to change by 1 and MPC's tempo to follow.
3. Shift + CC 7 again. Expect `tempo page off`.
4. Shift + CC 6 twice (500 ms apart). Expect `tap tempo: <bpm> BPM (...)` and the MPC
   tempo field updates to the rounded value.
5. Shift + CC 8. Expect `swing page: 50%` (or the current TC swing) and the swing digits
   on the grid; compare with the MPC's Timing Correct window (Main Mode, TC field):
   both must show the same number.
6. Press CC 80. Expect `swing: 51%` and the MPC TC Swing field shows 51%. Press CC 70
   to return to 50%. Values are clamped to 50-75; confirm the TC field never leaves
   that range.
7. Shift + CC 8 again. Expect `swing page off`.
8. Record some loose notes on a clip, then press CC 40 (quantize). Expect
   `quantize applied` and the notes snap per the current TC settings.

## 7. Teardown

1. Remove the script folder and restart MPC.
2. Expect `unloaded` and the LPP3 surface dark.
3. The MPC project is untouched.

## 8. Degrade checks

1. If the aperture is missing (e.g. a different firmware), expect
   `aperture MISSING: clip surface disabled` and the script still loads.
2. Transport and track row/function buttons should still work.

## Expected journal lines

```
LaunchpadProMK3: aperture ok
LaunchpadProMK3: clipProperties ok
LaunchpadProMK3: loaded
LaunchpadProMK3: TriggerClip(0,7)
LaunchpadProMK3: TriggerRow(0)
LaunchpadProMK3: hold recArm
LaunchpadProMK3: SetRecArm(true) track 0
LaunchpadProMK3: hold mute
LaunchpadProMK3: SetMute(true) track 1
LaunchpadProMK3: hold solo
LaunchpadProMK3: SetSolo(true) track 2
LaunchpadProMK3: hold stopClip
LaunchpadProMK3: StopClipsOnTrack(3)
LaunchpadProMK3: SelectTrack(0)
LaunchpadProMK3: adjust volume track 0
LaunchpadProMK3: Volume track 0 = 1.000
LaunchpadProMK3: Play
LaunchpadProMK3: Stop
LaunchpadProMK3: Record
LaunchpadProMK3: Undo
LaunchpadProMK3: Redo
LaunchpadProMK3: swing page: 50%
LaunchpadProMK3: swing: 51%
LaunchpadProMK3: swing: 50%
LaunchpadProMK3: swing page off
LaunchpadProMK3: quantize applied
LaunchpadProMK3: unloaded
```
