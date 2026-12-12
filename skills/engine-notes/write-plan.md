# write-plan, in Godot

**What "concrete" means in a phase's *Build* list.** `.gd`, `.tscn` and `.tres` paths, node
names, signal names, resource shapes:

```markdown
**Build:**
- `player/player.gd` — what changes and why
- (new) `scenes/thing.tscn` — nodes, signal wiring
```

**The decisions that shape a plan here**, beside the ones `write-plan` lists: the node and
scene structure, and the choice of an addon.

**The constraints line.** `Constraints: Godot <x.y>, <single-player / multiplayer>, <save-format facts>`,
and under *Read first* the scenes, scripts and resources that matter:
`path/to/scene.tscn`, `path/to/script.gd`.

**Green.** Every phase leaves the project importing, parsing and loading, with its tests
passing: the `godot-verify` skill. The exit criterion that says so, word for word:

```
- `godot --headless --path . --import && godot --headless --path . --quit` exits 0
```

A phase that ends with a scene that won't open is not done.

**Designer-tunable** means a value in a `.tres` resource, not a constant in a script.

**A kickoff prompt's extra sentence**, when the plan cannot know it: "the `.godot/` cache is
stale, re-import first".

Structural edits of a scene are planned as `godot-scene-surgery` does them, never as hand
edits of the `.tscn`.
