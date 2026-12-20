# sound-design, in Godot

*Adapted from the skill `godot-audio` of awesome-gamedev-agent-skills (Apache-2.0), and its
`check_audio_buses.gd`, and MODIFIED: see the pack's NOTICE.*

**The players.** `AudioStreamPlayer` for music, the interface and sounds that are everywhere;
`AudioStreamPlayer2D` where distance and panning matter. Set each player's `bus`.

**The buses.** The bus layout is the file `audio/buses/default_bus_layout` names in `project.godot`
(`res://default_bus_layout.tres` when it names none): Master, and one bus each for `Music` and `SFX`
when the game sets them apart. A bus name in a scene or in code that the layout does not have plays
on Master without a word, and the volume slider then misses it. Check every name before you finish:

```bash
"$GODOT_BIN" --headless --path . --script "$SKILL_DIR/scripts/check_audio_buses.gd"
```

It exits with 1 and names each unknown bus with its file and line, 0 when all are known.

**Volume is in decibels.** Use the linear helpers for 0 to 1: `volume_linear` on a player,
`AudioServer.set_bus_volume_linear()` on a bus, and mute at 0 (`linear_to_db(0.0)` is minus infinity).
The settings screen's volume slider sets a bus this way (`godot-ui`, "Settings that are kept, and
heard"); the states check reads the bus.

**Several of one sound.** A player plays one sound at a time unless its `max_polyphony` is raised; a
sound played again quickly (steps, shots) cuts itself off at 1. An `AudioStreamRandomizer` as the
stream varies the pitch and the take without code.

**Loops are an import setting.** Music loops when its import says so (`loop` in the `.ogg` or `.mp3`'s
`.import`, or `loop_mode` of a WAV), not on the player. Read the `.import` file to check it.

**Nobody hears it in a run.** Headless, Godot's dummy driver still plays in real time, so `playing`,
`get_playback_position()` and `finished` can be checked by a script; loudness and the mix cannot.
Say so in the item's report.
