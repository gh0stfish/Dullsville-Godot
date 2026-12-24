extends "res://scripts/story/store/store_part.gd"
## The store, beat 4: a woman wants a refund for a kettle that isn't the
## shop's. Todd looks it over, then questions her claim by claim.

## Wrong answers before the rookie gives in and refunds her.
const MISTAKES := 2

var lady: CharacterBody3D

var _on_her_way := false
var _at_the_counter := false


## She comes in as Todd picks up the first box, and has a look round like
## anyone else.
func lady_comes_in() -> void:
	if lady != null:
		return
	lady = _spawn(story.lady_look, 5150, 1, 1)
	Sound.play_at("door_chime", lady.global_position)
	speakers.lady = lady
	lady.came_from_outside = true
	lady.set_role("Browsing")


## She's seen enough: over to the counter, where she waits.
func lady_to_counter() -> void:
	_on_her_way = true
	lady.set_role("Idle")
	await _walk(lady, _point("RefundSpot"))
	lady.face(till.cashier_spot.global_position - lady.global_position)
	_at_the_counter = true


# ---- the beat --------------------------------------------------------------------

## 4. She's at the counter by now, or nearly. The rookie doesn't shout across
## the shop: he waits for Todd to come back.
func play() -> void:
	if not _on_her_way:   # picked up from a save: she's only just come in
		lady_comes_in()
		lady_to_counter()
	_kettle_on_the_counter()
	_ui.set_objective(_lines.objectives.back_to_till)
	_mark([[rookie, 2.3]])
	await _wait_until_near(rookie, story.EARSHOT)
	while not refund_kettle.visible or _ui.busy:
		await _tick()
	_mark([])
	rookie.face(player.global_position - rookie.global_position)
	await _talk(_lines.refund_call)
	_ui.set_objective(_lines.objectives.refund)
	var talk := Interactable.new()
	talk.prompt = "Talk"
	talk.reach = 2.6       # across the counter
	talk.priority = 10     # she comes before small talk
	lady.add_child(talk)
	_mark([[lady, 2.3]])
	await talk.interacted
	_mark([])
	talk.enabled = false
	set_flag("refund_won", await _interrogation())
	# Refunded: the rookie takes the kettle behind the counter. Caught out: she
	# takes it back with her ("I'll be back.").
	refund_kettle.visible = false
	Sound.play_at("pick_box", refund_kettle.global_position)
	_send_out(lady)


## Once she's at the counter and the shelf is tidy, the kettle goes on the
## counter, and the suspicious man comes in.
func _kettle_on_the_counter() -> void:
	while not _at_the_counter:
		await _tick()
	refund_kettle.visible = true
	story.stranger.visit()


## Questions the woman claim by claim. Two wrong answers and she gets her
## refund anyway. Returns true if Todd catches her out.
func _interrogation() -> bool:
	_lock(true)
	player.face(lady.global_position - player.global_position)
	# "Look first. Talk second." Todd looks for himself: the clue lines play
	# when he finds them in the inspect view. What he misses he can't use: an
	# answer that "needs" a clue is only there once it's been found. Until then
	# he can ask for another look instead, which costs nothing.
	var clue_lines: Dictionary = _lines.inspect.refund_kettle   # clue -> line text
	var intro: Array = _lines.refund_intro
	await _say(intro.filter(func(l: Array) -> bool: return not clue_lines.values().has(l[1])))
	_ui.close()
	var found: Array = await _look_for_yourself(refund_kettle.get_node("Inspect"), intro, clue_lines)
	var mistakes := 0
	for claim in _lines.refund_claims:
		var solved := false
		while not solved and mistakes < MISTAKES:
			await _say(claim.claim)
			var options: Array = claim.options
			options = options.map(func(o: Dictionary) -> Dictionary:
				if not o.has("needs") or o.needs in found:
					return o
				return {"text": _lines.refund_look_again, "look": true})
			var pick: int = await _ui.choose(options.map(func(o: Dictionary) -> String: return o.text),
					_names.get("todd", "Todd"), story._portrait("todd", "normal"))
			if options[pick].has("look"):
				await _say(_lines.refund_looking)
				_ui.close()
				found = await _look_for_yourself(refund_kettle.get_node("Inspect"), intro, clue_lines)
				continue
			await _say(options[pick].reply)
			if options[pick].correct:
				solved = true
			else:
				mistakes += 1
		if mistakes >= MISTAKES:
			break
	var won := mistakes < MISTAKES
	await _say(_lines.refund_win if won else _lines.refund_lose)
	_ui.close()
	_lock(false)
	return won


## Lets Todd move again until he's inspected `thing` (inspect mode, then
## interact) and put it down. Each clue found plays its line from `lines`.
## Returns the clues found.
func _look_for_yourself(thing: Node3D, lines: Array, clue_lines: Dictionary) -> Array:
	var before: String = _ui.objective
	_ui.set_objective(_lines.objectives.inspect_kettle)
	_mark([[thing, 0.6]])
	var play_clue := func(clue: String) -> void:
		for line in lines:
			if line[1] == clue_lines.get(clue, ""):
				await story._say_line(line)
				_ui.close()
	thing.found.connect(play_clue)
	_lock(false)
	var found: Array = await thing.inspected
	# A clue line might still be up as the view is put down.
	while _ui.busy:
		await _tick()
	thing.found.disconnect(play_clue)
	_lock(true)
	_mark([])
	_ui.set_objective(before)
	return found
