class_name Grabbable
extends RigidBody3D
## Anything the grab beam can hold: valuables, the cart, doors, props, small monsters.
## The beam sets a hold target; this body moves itself toward it with a limited acceleration.
## Lifting follows REFERENCE §2.4: mass up to the holder's capacity lifts cleanly, up to 1.5x
## capacity sags and drags, above that it can only be pushed.
## It also measures impacts (sudden speed changes while touching something) for _on_impact().
## Collision layer: Layers.ITEM. Mass is the body's own `mass` (in the reference's mass units).

signal grabbed(by: Node)
signal released(by: Node)
signal impacted(speed_change: float, other: Node)

## Shown by the HUD when the player aims at it.
@export var display_name: String = "Object"

## Who holds it (the player), or null. The holder has release().
var holder: Node = null
var hold_target: Vector3
var hold_basis: Basis
## Mass the holder lifts cleanly.
var hold_capacity: float = 3.6
var hold_gain: float = 12.0
var hold_turn_gain: float = 10.0
## Max acceleration when lifting cleanly (m/s²): keeps light items from snapping and faking impacts.
var hold_max_accel: float = 60.0
## Point on the body the beam holds, in the body's local space.
var hold_local_point: Vector3
## How many times it was grabbed (the first grab has a grace period for valuables).
var grab_count: int = 0
var last_grab_time: float = -100.0
var last_release_time: float = -100.0
## When each body (instance id) was last hurt by this item: one hurt per contact burst.
var _hurt_times: Dictionary = {}

## Seconds after a release in which the item still counts as thrown and hurts what it hits.
@export_range(0.0, 10.0, 0.1) var thrown_seconds: float = 2.0
## Seconds before the same body can be hurt by this item again.
@export_range(0.0, 2.0, 0.05) var hurt_cooldown: float = 0.4

var _v_out: Vector3 = Vector3.ZERO
var _born: float


func _ready() -> void:
	collision_layer = Layers.ITEM
	collision_mask = Layers.WORLD | Layers.PLAYER | Layers.MONSTER | Layers.ITEM
	contact_monitor = true
	max_contacts_reported = 4
	# Small fast items must not pass through thin walls (cart sides, shelves).
	continuous_cd = true
	_born = now()
	add_to_group(&"grabbable")


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func age() -> float:
	return now() - _born


## 1 or more lifts cleanly; between 0.67 and 1 sags; below that only pushes.
func lift_ratio(capacity: float) -> float:
	return capacity / maxf(mass, 0.01)


func start_hold(by: Node, world_point: Vector3, capacity: float) -> void:
	holder = by
	hold_capacity = capacity
	hold_local_point = to_local(world_point)
	hold_target = world_point
	hold_basis = global_basis
	grab_count += 1
	last_grab_time = now()
	sleeping = false
	var r := lift_ratio(capacity)
	var how := "lifts" if r >= 1.0 else ("sags, drag only" if r >= 1.0 / 1.5 else "too heavy, push only")
	Log.info("grab", "%s grabbed by %s (mass %.2f, capacity %.1f: %s)" % [display_name, by.name, mass, capacity, how])
	grabbed.emit(by)


## Lets go. `speed_cap` limits the throw speed (m/s); 0 keeps the speed it has.
func end_hold(speed_cap: float = 0.0) -> void:
	if holder == null:
		return
	var by := holder
	holder = null
	last_release_time = now()
	if speed_cap > 0.0 and linear_velocity.length() > speed_cap:
		Log.info("grab", "%s throw capped from %.1f to %.1f m/s" % [display_name, linear_velocity.length(), speed_cap])
		linear_velocity = linear_velocity.limit_length(speed_cap)
		_v_out = linear_velocity
	Log.info("grab", "%s released at %.1f m/s" % [display_name, linear_velocity.length()])
	released.emit(by)


## How heavy it feels to the holder (slows walking). Things that roll, like the driven cart, override it.
func carry_mass() -> float:
	return mass


## Where the held point is now, in world space.
func held_point() -> Vector3:
	return to_global(hold_local_point)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var expected := _v_out + state.total_gravity * dt
	var change := (state.linear_velocity - expected).length()
	if state.get_contact_count() > 0 and change > 0.5:
		var other := state.get_contact_collider_object(0) as Node
		_impact(change, other)
	if holder != null:
		_apply_hold(state, dt)
	_v_out = state.linear_velocity


func _apply_hold(state: PhysicsDirectBodyState3D, dt: float) -> void:
	var point := state.transform * hold_local_point
	var wanted := (hold_target - point) * hold_gain
	# Acceleration that would reach the wanted velocity this tick, holding against gravity.
	var accel := (wanted - state.linear_velocity) / dt - state.total_gravity
	var g := state.total_gravity.length()
	var r := lift_ratio(hold_capacity)
	var limit := hold_max_accel
	if r < 1.0:
		# Too heavy to lift: the beam can't beat gravity, so it sags and drags.
		limit = g * r * (1.0 if r >= 1.0 / 1.5 else 0.5)
	accel = accel.limit_length(limit)
	# The engine adds gravity itself after this call.
	state.linear_velocity += accel * dt
	if r < 1.0:
		return
	# Turn toward the held orientation.
	var diff := (hold_basis * state.transform.basis.inverse()).get_rotation_quaternion()
	var axis := diff.get_axis()
	var angle := diff.get_angle()
	if angle > PI:
		angle -= TAU
	var wanted_spin := axis * angle * hold_turn_gain if is_finite(axis.x) else Vector3.ZERO
	state.angular_velocity = state.angular_velocity.lerp(wanted_spin, 0.3)


func _impact(change: float, other: Node) -> void:
	impacted.emit(change, other)
	_on_impact(change, other)


## Override to react to knocks. The base hurts what it hits when the knock is hard enough.
func _on_impact(change: float, other: Node) -> void:
	hurt_on_impact(change, other, null)


## Hurts `other` if it has Health: mass × the rules' damage for this knock's tier (REFERENCE §6.4).
func hurt_on_impact(change: float, other: Node, rules: ImpactRules) -> void:
	if other == null or other == holder:
		return
	var r := rules if rules != null else default_rules()
	var t := r.tier(change)
	if t == 0:
		return
	var health := Health.of(other)
	if health == null or health.get_parent().is_in_group(&"player"):
		return
	# Only swung or thrown items hurt (REFERENCE §6.4); a kicked or resting one does not.
	if holder == null and now() - last_release_time > thrown_seconds:
		return
	var id := health.get_instance_id()
	if now() - float(_hurt_times.get(id, -100.0)) < hurt_cooldown:
		return
	_hurt_times[id] = now()
	var amount := mass * r.hurt_per_mass[t - 1]
	health.hurt(amount, self, "%s knock from %s at %.1f m/s%s" % [ImpactRules.tier_name(t), display_name, change, " (held)" if holder != null else ""])


static var _rules_cache: ImpactRules
static func default_rules() -> ImpactRules:
	if _rules_cache == null:
		_rules_cache = load("res://core/impact_rules.tres") as ImpactRules
	return _rules_cache
