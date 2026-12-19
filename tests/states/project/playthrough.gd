extends RefCounted
## The fixture's play-through: title, play, pause, settings (the volume down two steps), back to
## the pause screen, play, the round lost, tried again, and won. Without a pause screen (the
## variant no-pause) the settings are opened from the title.

const LIMIT := 600


func step(run) -> void:
	var no_pause := FileAccess.file_exists("res://variants/no-pause.txt")
	if run.stage_frame > LIMIT:
		run.fail("stage %d did not end in %d frames, at %s" % [run.stage, LIMIT, run.state()])
		return
	match run.stage:
		0: # The title: Settings first without a pause screen, else Play.
			if no_pause:
				_at(run, {20: "ui_down", 30: "ui_accept"})
				if run.state() == "settings":
					run.next("Settings on the title opened the settings")
					run.stage = 3
			else:
				_at(run, {20: "ui_accept"})
				if run.state() == "play":
					run.next("Play on the title started the round")
		1: # Escape pauses.
			_at(run, {20: "pause"})
			if run.state() == "pause":
				run.next("Escape paused the game")
		2: # Down to Settings, Enter.
			_at(run, {10: "ui_down", 20: "ui_accept"})
			if run.state() == "settings":
				run.next("Settings on the pause screen opened the settings")
		3: # The volume down two steps, then back.
			_at(run, {10: "ui_left", 20: "ui_left", 40: "ui_cancel"})
			if run.stage_frame > 40 and run.state() in ["pause", "title"]:
				run.next("Escape went back from the settings")
		4: # Back to the game: Escape on the pause screen, Enter on the title.
			_at(run, {20: "ui_accept" if no_pause else "pause"})
			if run.state() == "play":
				run.next("the round goes on")
		5: # The time runs out.
			if run.state() == "fail":
				run.next("the round was lost")
		6: # Try again.
			_at(run, {20: "ui_accept"})
			if run.state() == "play":
				run.next("Try again started a new round")
		7: # Collect three times.
			_at(run, {10: "collect", 20: "collect", 30: "collect"})
			if run.state() == "win":
				run.finish("title, play, pause, settings, fail, retry and win")


func _at(run, taps: Dictionary) -> void:
	if taps.has(run.stage_frame):
		run.tap(taps[run.stage_frame])
