extends Node3D
## The shop counter: a queue of customers and whoever is serving.
##
## Children (Marker3D):
##   CashierSpot   where the person serving stands
##   ServeSpot     where the customer being served stands
##   Queue1, Queue2, ...   the line behind them, in order
## The cashier NPC (the rookie) serves the customer at ServeSpot by himself
## whenever he's at CashierSpot. When Todd is the one behind the till, the
## customer waits for him: the story script calls serve_now() when the
## player presses interact (player_can_serve() says when that's possible).

signal customer_served(customer: Node3D)

## The NPC who works the till (the rookie).
@export var cashier: Node3D
## The player; also counts as staffing the till when standing at it.
@export var player: Node3D
## Seconds to ring someone up (picked in this range).
@export var min_serve_time := 3.0
@export var max_serve_time := 6.0

var _queue: Array[Node3D] = []
var _serve_timer := 0.0
var _serve_needed := 0.0

@onready var cashier_spot: Marker3D = $CashierSpot
@onready var serve_spot: Marker3D = $ServeSpot
@onready var _queue_spots: Array[Marker3D] = _find_queue_spots()


func _enter_tree() -> void:
	add_to_group("shop_till")


func join(customer: Node3D) -> void:
	if customer not in _queue:
		_queue.append(customer)


func leave(customer: Node3D) -> void:
	var was_front := not _queue.is_empty() and _queue[0] == customer
	_queue.erase(customer)
	if was_front:
		_serve_timer = 0.0


## Where this customer should stand right now: the serve spot if they're
## first, otherwise their place in the line.
func place_for(customer: Node3D) -> Vector3:
	var i := _queue.find(customer)
	if i < 0:
		return customer.global_position   # not in the line
	if i == 0:
		return serve_spot.global_position
	if i - 1 < _queue_spots.size():
		return _queue_spots[i - 1].global_position
	# Longer line than markers: carry on in the same direction.
	var last := _queue_spots[-1].global_position
	var step := last - (_queue_spots[-2].global_position if _queue_spots.size() > 1 else serve_spot.global_position)
	return last + step * (i - _queue_spots.size())


## The way someone at their place should face: the customer being served
## faces the counter, everyone else faces the front of the line.
func facing_for(customer: Node3D) -> Vector3:
	var i := _queue.find(customer)
	var d := cashier_spot.global_position - serve_spot.global_position
	if i == 1:
		d = serve_spot.global_position - _queue_spots[0].global_position
	elif i > 1 and i - 2 < _queue_spots.size() - 1:
		d = _queue_spots[i - 2].global_position - _queue_spots[i - 1].global_position
	d.y = 0.0
	return d.normalized()


func is_staffed() -> bool:
	return _cashier_at_post() or _player_at_post()


func _cashier_at_post() -> bool:
	return cashier != null and is_instance_valid(cashier) and cashier.visible 			and _flat_distance(cashier, cashier_spot.global_position) < 0.9


func _player_at_post() -> bool:
	return player != null and is_instance_valid(player) and _flat_distance(player, cashier_spot.global_position) < 1.3


## True when Todd is behind the till and a customer is waiting at the counter.
func player_can_serve() -> bool:
	return _player_at_post() and not _cashier_at_post() and not _queue.is_empty() 			and is_instance_valid(_queue[0]) and _flat_distance(_queue[0], serve_spot.global_position) < 0.45


## Rings up the customer at the counter straight away (Todd serving).
func serve_now() -> void:
	if _queue.is_empty():
		return
	var front: Node3D = _queue.pop_front()
	_serve_timer = 0.0
	if front.has_method("on_served"):
		front.on_served()
	customer_served.emit(front)


func _physics_process(delta: float) -> void:
	# Drop anyone who has gone (freed shoppers can't go through a typed filter).
	var still_here: Array[Node3D] = []
	for c in _queue:
		if is_instance_valid(c):
			still_here.append(c)
	_queue = still_here
	var serving := false
	if not _queue.is_empty() and _cashier_at_post():
		var front := _queue[0]
		if _flat_distance(front, serve_spot.global_position) < 0.45:
			serving = true
			if _serve_timer == 0.0:
				_serve_needed = randf_range(min_serve_time, max_serve_time)
			_serve_timer += delta
			if _serve_timer >= _serve_needed:
				_queue.pop_front()
				_serve_timer = 0.0
				if front.has_method("on_served"):
					front.on_served()
				customer_served.emit(front)
	if not serving:
		_serve_timer = 0.0
	# Scanning items: the cashier plays the reach pose now and then.
	if cashier and is_instance_valid(cashier) and "is_interacting" in cashier:
		cashier.is_interacting = serving and fmod(_serve_timer, 0.8) < 0.4


func _find_queue_spots() -> Array[Marker3D]:
	var spots: Array[Marker3D] = []
	var i := 1
	while has_node("Queue%d" % i):
		spots.append(get_node("Queue%d" % i))
		i += 1
	return spots


static func _flat_distance(node: Node3D, point: Vector3) -> float:
	var d := node.global_position - point
	d.y = 0.0
	return d.length()
