class_name Grabbable
extends RigidBody3D
## Anything the grab beam can hold: valuables, the cart, crates, monster parts.
## The beam sets a hold target; this body moves itself toward it with a limited force, so heavy
## things are slow, can't be lifted by a weak beam, and swing into walls.
## It also measures impacts (sudden speed changes while touching something) for _on_impact().
## Collision layer: Layers.ITEM. Mass is the body's own `mass`.

signal grabbed(by: Node)
signal released(by: Node)
signal impacted(speed_change: float, other: Node)

## Shown by the HUD when the player aims at it.
@export var display_name: String = "Object"

## Who holds it (the grab beam), or null.
var holder: Node = null
var hold_target: Vector3
var hold_basis: Basis
## Force limit of the holder, in newtons.
var hold_strength: float = 0.0
var hold_gain: float = 12.0
var hold_turn_gain: float = 10.0
## Max acceleration from the holder (m/s²): keeps light items from snapping and faking impacts.
var hold_max_accel: float = 60.0
## Point on the body the beam holds, in the body's local space.
var hold_local_point: Vector3

var _v_out: Vector3 = Vector3.ZERO
var _born: float


func _ready() -> void:
	collision_layer = Layers.ITEM
	collision_mask = Layers.WORLD | Layers.PLAYER | Layers.MONSTER | Layers.ITEM
	contact_monitor = true
	max_contacts_reported = 4
	_born = Time.get_ticks_msec() / 1000.0
	add_to_group(&"grabbable")


func age() -> float:
	return Time.get_ticks_msec() / 1000.0 - _born


func start_hold(by: Node, world_point: Vector3, strength: float) -> void:
	holder = by
	hold_strength = strength
	hold_local_point = to_local(world_point)
	hold_target = world_point
	hold_basis = global_basis
	sleeping = false
	Log.info("grab", "%s grabbed by %s (mass %.1f kg, strength %.0f N)" % [display_name, by.name, mass, strength])
	grabbed.emit(by)


func end_hold() -> void:
	if holder == null:
		return
	var by := holder
	holder = null
	Log.info("grab", "%s released at %.1f m/s" % [display_name, linear_velocity.length()])
	released.emit(by)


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
	var limit := minf(hold_strength / maxf(mass, 0.01), hold_max_accel)
	accel = accel.limit_length(limit)
	# The engine adds gravity itself after this call.
	state.linear_velocity += accel * dt
	# Turn toward the held orientation.
	var diff := (hold_basis * state.transform.basis.inverse()).get_rotation_quaternion()
	var axis := diff.get_axis()
	var angle := diff.get_angle()
	if angle > PI:
		angle -= TAU
	var wanted_spin := axis * angle * hold_turn_gain if is_finite(axis.x) else Vector3.ZERO
	state.angular_velocity = state.angular_velocity.lerp(wanted_spin, clampf(limit * dt / 4.0, 0.05, 0.5))


func _impact(change: float, other: Node) -> void:
	impacted.emit(change, other)
	_on_impact(change, other)


## Override to react to knocks. The base hurts what it hits when the knock is hard enough.
func _on_impact(change: float, other: Node) -> void:
	hurt_on_impact(change, other, null)


## Hurts `other` if it has Health and the knock passes the rules.
func hurt_on_impact(change: float, other: Node, rules: ImpactRules) -> void:
	if other == null or other == holder:
		return
	var r := rules if rules != null else _default_rules()
	if change < r.hurt_min_speed:
		return
	var health := Health.of(other)
	if health == null:
		return
	var by_player := holder != null
	var amount := mass * (change - r.hurt_min_speed) * r.hurt_per_kg_speed
	health.hurt(amount, self, "hit by %s at %.1f m/s%s" % [display_name, change, " (held)" if by_player else ""])


static var _rules_cache: ImpactRules
static func _default_rules() -> ImpactRules:
	if _rules_cache == null:
		_rules_cache = load("res://core/impact_rules.tres") as ImpactRules
	return _rules_cache
