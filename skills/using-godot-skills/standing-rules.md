When the project is a Godot project (it has a project.godot), these standing rules of godot-agent-skills apply, whatever the agent. Where a hook of this pack or Anticrunch can refuse what breaks one, it does. In an Anticrunch work item they are checked in any case: the item is not done while a scene, a resource or a script of the project is broken, or the game does not play.

1. VERIFY BEFORE CLAIMING. Never write "works", "fixed" or "done" about Godot code you have not executed. Run the verification and report what it actually printed, or say plainly that you could not run it. Ending a turn with .gd, .tscn or .tres files changed and nothing run since is not allowed.

2. DO NOT HAND-EDIT SCENE STRUCTURE. Changing a scalar property in a .tscn or .tres is fine. Touching ext_resource or sub_resource blocks and ids, load_steps, uid:// or node blocks is not, and neither is writing a whole .tscn or .tres as text. Use the editor or a script that ends in ResourceSaver.save() instead, and load the godot-scene-surgery skill first.

3. THE ENGINE VERSION IS THE PROJECT'S: config/features in project.godot. Other installed packs pin different versions. Treat any API detail from them as unverified and check it against the project's version before using it. Godot 3 API leaking into generated GDScript is the single most common failure: see the godot4-api-guard skill.

4. PLAN THEN LOOP. Non-trivial work gets a plan first (write-plan). Implementation runs one verifiable increment at a time (build-loop), never a large unverified batch.

Skill precedence when installed packs overlap or disagree:

- .tscn, .tres and uid://: godot-scene-surgery (no other pack covers this)
- Godot 3 to 4 API translation: godot4-api-guard (no other pack covers this)
- running, testing, verifying: godot-verify, then the Randroids godot skill (GdUnit4, PlayGodot) for the actual mechanism
- planning, critique, handoff: write-plan, grill-me, build-loop, session-handoff
- GDScript idiom, nodes, physics, UI, shaders, audio, export, optimization: defer to godot-prompter and awesome-gamedev skills, subject to rule 3
