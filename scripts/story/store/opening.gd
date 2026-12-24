extends "res://scripts/story/store/store_part.gd"
## The store, beats 1 to 3: Todd serves at the till, the rookie gives up on the
## cereal shelf and asks him to swap, and Todd tidies aisle 2.

## The rookie waits for Todd to serve this many, or this long, before asking.
const SERVE_FIRST := 2
const ASK_AFTER := 35.0

var served := 0
## Todd went over to the rookie before he came to the till.
var requested := false
## The messy spot being tidied (for the store-sticker close-up).
var tidy_spot: Node3D

var _tidied := 0
var _serves := 0
var _serve_use: Node3D
var _fumble_time := 0.0


func set_up() -> void:
	for spot in _mess().get_children():
		var it := _interactable(spot)
		it.enabled = false
		it.interacted.connect(_tidy.bind(spot))
	_serve_use = Interactable.new()
	_serve_use.name = "ServeUse"
	_serve_use.prompt = "Serve"
	_serve_use.reach = 1.5
	_serve_use.priority = 10
	_serve_use.enabled = false
	level.get_node("LookAt/Register").add_child(_serve_use)
	_serve_use.interacted.connect(_serve_customer)
	till.customer_served.connect(_on_served)


func _physics_process(delta: float) -> void:
	# The rookie fiddling with the shelf until he gives up.
	if story.rookie_phase == "aisle" and rookie:
		_fumble_time += delta
		rookie.is_interacting = fmod(_fumble_time, 1.6) < 0.5
	# Todd serves at the till himself until the rookie takes over.
	if _serve_use:
		var can_serve: bool = story.rookie_phase in ["aisle", "walking"] and till.player_can_serve()
		if can_serve != _serve_use.enabled:
			_serve_use.enabled = can_serve
			_mark([[_serve_use, 1.3]] if can_serve else [])


# ---- beats ---------------------------------------------------------------------

## 1. Todd behind the till; the rookie in aisle 2, fighting the shelf.
## 2. He gives up and comes over, unless Todd goes to him first.
func serve_and_swap() -> void:
	rookie.face(Vector3(0, 0, 1))
	_ui.set_objective(_lines.objectives.serve)
	await _talk(_lines.start)
	var waited := 0.0
	while not requested and served < SERVE_FIRST and waited < ASK_AFTER:
		await _tick()
		waited += get_physics_process_delta_time()

	if not requested:
		story.rookie_phase = "walking"
		rookie.is_interacting = false
		var greet := _point("RookieGreet")   # across the counter from the till
		rookie.walk_speed = 1.9   # flustered
		rookie.walk_to(greet)
		while not requested and rookie.flat_distance_to(greet) > 0.3:
			await _tick()
			if not rookie.is_walking() and rookie.flat_distance_to(greet) > 0.3:
				rookie.walk_to(greet)
	story.rookie_phase = "asking"
	rookie.stop()
	rookie.is_interacting = false
	_face_the_rookie()
	await _talk(_lines.rookie_asks)
	set_flag("rookie_asked")
	_mark([])
	_swap_places()


## 3. Tidy aisle 2.
func tidy_the_shelf() -> void:
	_show_what_is_left()
	for spot in _mess().get_children():
		_interactable(spot).enabled = true
	while _tidied < _mess().get_child_count():
		await _tick()
	_mark([])
	await _talk(_lines.mess_done)
	set_flag("shelf_tidied")
	story.rookie_phase = "done"


# ---- picking it up from a save ---------------------------------------------------

## The rookie has asked and is on his way to the till.
func already_swapped() -> void:
	rookie.is_interacting = false
	rookie.global_position = _point("RookieGreet")
	_swap_places()


## The shelf's done, and the rookie is behind the till.
func already_tidied() -> void:
	already_swapped()
	rookie.global_position = till.cashier_spot.global_position
	for spot in _mess().get_children():
		spot.visible = false
	_tidied = _mess().get_child_count()
	story.rookie_phase = "done"


# ---- the till --------------------------------------------------------------------

## The rookie takes the till, and Todd can leave the booth.
func _swap_places() -> void:
	level.get_node("PlayerWalls/BoothGate/Shape").set_deferred("disabled", true)
	rookie.walk_speed = 1.4
	rookie.set_role("Cashier")
	story.rookie_phase = "cashier"


func _on_served(_customer: Node3D) -> void:
	served += 1
	Sound.play_at("register", till.serve_spot.global_position)


## Todd rings up the customer at the counter (before the rookie takes over).
func _serve_customer() -> void:
	if _ui.busy or not till.player_can_serve():
		return
	var customer: Node3D = till._queue[0]
	speakers.customer = customer
	customer.held = true
	customer.face(player.global_position - customer.global_position)
	player.is_interacting = true
	var lines: Array = _lines.customer_counter if _serves == 0 else _lines.customer_counter_quick.pick_random()
	await _talk(lines)
	player.is_interacting = false
	_serves += 1
	if is_instance_valid(customer):
		customer.held = false
		till.serve_now()


# ---- the shelf -------------------------------------------------------------------

func _mess() -> Node3D:
	return story.mess


func _show_what_is_left() -> void:
	_ui.set_objective(_lines.objectives.shelf % [_tidied, _mess().get_child_count()])
	var left: Array = []
	for spot in _mess().get_children():
		if spot.visible:
			left.append([spot, 0.9])
	_mark(left)


func _tidy(spot: Node3D) -> void:
	var it := _interactable(spot)
	if not it.enabled:
		return
	it.enabled = false
	story.refund.lady_comes_in()   # with the first box
	player.action = ""
	player.is_interacting = true
	tidy_spot = spot
	Sound.play("shelf")
	await _talk([_lines.mess[_tidied % _lines.mess.size()]])
	player.is_interacting = false
	spot.visible = false
	_tidied += 1
	var all := _mess().get_child_count()
	if _tidied == all - 1:
		story.refund.lady_to_counter()   # one to go: she's there before Todd is
	# He carries what he's picked up until the shelf is done.
	player.action = "carry" if _tidied < all else ""
	if _tidied < all:
		_show_what_is_left()
