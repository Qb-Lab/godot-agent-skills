---
name: game-export
description: Export a finished Godot game as a Windows program a friend can run without Godot, pack it into one zip, and prove it by starting the exported program once outside the editor. Use when Anticrunch opens the export step of a game pipeline; when the user asks to export, package, build or ship the game, wants an exe, a zip or "something to send to a friend"; or when an exported game does not start, shows a grey window, or is missing a picture or a sound that the editor shows.
category: production
---

# Game Export

A game that runs from the editor is not yet a game somebody else can run. The export leaves
out what the project never referenced, the release build drops the checks the editor makes,
and nobody notices until a friend opens the zip. So this skill does three things in order:
it exports, it packs, and it starts the result the way the friend will.

You change nothing of the game here. If the exported program does not hold up, the fault is
almost always in how the game loads its files, and you fix that one thing and export again.
You do not improve the game on the way out.

## What must be true before you start

- The game plays: `tools/anticrunch_playcheck.gd` passed for the last item built. If it does not
  pass now, stop and say so. An export of a broken game is a broken program.
- Godot's export templates for the Godot on this machine are installed. Anticrunch checks that
  some are (the session's starting context lists "Godot export template for Windows"), not
  that their version is the engine's. If the export says `No export template found`, that
  is the case: say which version it asked for and stop. **Never download templates.** The
  user installs them from Godot's own editor (Editor, Manage Export Templates).
- `tools/anticrunch_export.gd` is in the project. If it is not (the project was planned before
  this skill existed), copy Anticrunch's scripts again:

  ```bash
  "$GODOT_BIN" --headless --path . --script "<folder of this SKILL.md>/../game-director/scripts/install.gd"
  ```

## 1. The preset

Godot exports by a preset in `export_presets.cfg`, in the project folder. If the file has a
preset named `windows` already, leave it. Otherwise write this one with the file tools (add
it as the next `[preset.N]` if the file has others):

```ini
[preset.0]

name="windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="build/windows/<Name>.exe"

[preset.0.options]

binary_format/embed_pck=true
binary_format/architecture="x86_64"
application/modify_resources=false
```

- `<Name>` is the game's name from `project.godot` (`config/name`), in letters, digits and
  dashes only: `Ember-Run.exe`. No spaces: the command below is run unquoted.
- `embed_pck=true` makes the game one file. A friend cannot lose half of it.
- `modify_resources=false` leaves the program's icon and details as the template's. Setting
  them needs a tool (`rcedit`) Anticrunch does not have. Say in your reply that the icon is
  Godot's.
- The preset is named `windows`, one word, for the same reason as the name.

If the game loads anything by a path it builds at run time (`load("res://levels/level_%d.tscn" % n)`,
a folder it lists), those files are exported only because the filter is `all_resources`.
Files that are no resources (a `.json` or `.txt` the game reads) are not: list them in
`include_filter`, as `"*.json"` or by folder.

## 2. The folder

The export goes into `build/` in the project, which is neither the game nor its history:

- `build/.gdignore`, an empty file, so that Godot does not import what is in there and the
  next export does not pack the last one.
- A line `build/` in the project's `.gitignore`. A program of a hundred megabytes must not
  go into every checkpoint.

Write both with the file tools.

## 3. Export

```bash
"$GODOT_BIN" --headless --path . --export-release windows build/windows/<Name>.exe
```

It takes under a minute. Godot ends with exit code 0 even for some exports that failed, so
read what it printed, and trust only the next two steps.

If `build/windows/` holds a program of another name from an earlier export, the check will
refuse two programs. Ask the user before deleting anything; in an unattended run, export
under the name that is already there.

## 4. Pack

```bash
"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_export.gd -- pack
```

This writes `build/<Name>-windows.zip` with everything in `build/windows/`. That zip is
what the user sends.

## 5. Start it once

```bash
"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_export.gd
```

This is the step's done-check, and Anticrunch runs it again after you. It starts the exported
program by itself, without Godot and without the project folder behind it, for ten seconds
of game time, and fails when:

| It says | What it means | What to do |
| --- | --- | --- |
| `is older than <file>` | The game changed after the export | Export and pack again |
| `ended with exit code` other than 0, no error listed | The release build crashed. It has none of the editor's checks: a call on a null value is a crash here | Find it with `tools/anticrunch_playcheck.gd`, which runs the same game with the checks on. Fix it, export again |
| `No loader found`, `Failed loading resource`, `Cannot open file` | A file the game loads is not in the program | See "The preset" above: a path built at run time, or a file that is no resource |
| `was still running` | The game does not get through its first frames | The same as a play-check that hangs |
| `is missing: run this script with 'pack'` | You exported and did not pack | Step 4 |

A fix here is a change to the game. Run `tools/anticrunch_playcheck.gd` after it, before you
export again.

## What it does not prove

The check runs without a window. It proves the program starts alone, loads what it needs
and does not crash. It does not prove that it draws: the pictures of the build step showed
the game from the editor, and the exported program uses the same renderer. Say so in your
reply, and ask the user to start the program once themself.

Windows shows a warning the first time an unsigned program from somewhere else is started
("Windows protected your PC", then More info, Run anyway). The friend will see it. Signing
is not part of this skill. Say that in your reply too.

## When you are done

Reply with: the program and its size, the zip and its size, what the check printed, the two
caveats above, and where the zip is. Record in `HANDOFF.md` that the game was exported,
from which state of the game, and how to do it again (steps 3 to 5).
