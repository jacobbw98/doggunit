class_name DogGunPickup
extends Node3D

const DISPLAY_SCALE := 3.0
const STAND_HEIGHT := 0.9

var run: Node
var room: Node3D
var room_id: int = -1
var gun: Gun
var available := true
var _busy := false
var _label: Label3D
var _stand: Node3D
var _age := 0.0
var _gun_base_y := 1.05
var _visual_center := Vector3.ZERO
var _was_reloading := false

func configure(owner_run: Node, owning_room: Node3D, dropped_gun: Gun) -> void:
	run = owner_run
	room = owning_room
	room_id = int(room.get("room_id"))
	gun = dropped_gun
	set_meta("room_id", room_id)

func _ready() -> void:
	# Fit the stand after the dog's animation has sampled this frame.
	process_priority = 1
	name = "DroppedDogGun"
	add_to_group("dog_gun_pickups")
	add_to_group("item_interactables")
	_stand = RoomEconomy.make_model("pedestal", STAND_HEIGHT, true)
	add_child(_stand)
	_label = RoomEconomy.make_label("", Color.WHITE)
	_label.position.y = 2.0
	add_child(_label)
	_show_gun()

func _process(delta: float) -> void:
	visible = available and RoomEconomy.room_visible(run, room)
	_age += delta
	if not is_instance_valid(gun):
		return
	if gun.is_reloading or _was_reloading:
		# The temporary treat is queued for deletion on the final frame.
		_fit_display()
		_was_reloading = gun.is_reloading or gun.has_node("ReloadTreat")
		if gun.is_reloading:
			return
		_refresh_label()
	gun.position.y = _gun_base_y + sin(_age * 2.0) * 0.04

func requires_interaction() -> bool:
	return true

func get_interaction_position() -> Vector3:
	return gun.to_global(_visual_center) if is_instance_valid(gun) else to_global(Vector3(0.0, 1.1, 0.0))

func get_interaction_text(actor_run: Node) -> String:
	if not available or _busy or not is_instance_valid(gun) or not RoomEconomy.can_interact(actor_run, room, self):
		return ""
	var inventory: WeaponManager = actor_run.get("player").weapon_manager
	var action := "Swap held dog for" if inventory.is_inventory_full() else "Pick up"
	return "%s %s" % [action, gun.stats.get_display_name()]

func interact(actor_run: Node) -> bool:
	if not available or _busy or not is_instance_valid(gun) or not RoomEconomy.can_interact(actor_run, room, self):
		return false
	var inventory: WeaponManager = actor_run.get("player").weapon_manager
	var selected: Gun = inventory.get_current_gun()
	if inventory.is_inventory_full() and (not is_instance_valid(selected) or selected.get_meta("on_walkies", false)):
		return false
	_busy = true
	var acquired := gun
	remove_child(acquired)
	acquired.transform = Transform3D.IDENTITY
	var previous: Gun = inventory.pickup_gun(acquired)
	acquired.refresh_item_visuals()
	actor_run.pickup_message.emit("Picked up " + acquired.stats.get_display_name())
	actor_run.status_changed.emit()
	if is_instance_valid(previous):
		# Retain the same object, ammo, and item bindings when a full pack swaps.
		gun = previous
		_show_gun()
		_busy = false
	else:
		gun = null
		available = false
		remove_from_group("dog_gun_pickups")
		remove_from_group("item_interactables")
		queue_free()
	return true

func _show_gun() -> void:
	if not is_instance_valid(gun):
		return
	if gun.get_parent() != self:
		add_child(gun)
	gun.transform = Transform3D.IDENTITY
	gun.visible = true
	gun.refresh_item_visuals()
	# Refreshing cosmetics reapplies any active reload pose. Rebase from an
	# upright display transform so that the held scale and bow aren't baked in.
	gun.transform = Transform3D(Basis.from_scale(Vector3.ONE * DISPLAY_SCALE), Vector3.ZERO)
	gun.rebase_reload_animation(gun.transform)
	_was_reloading = gun.is_reloading
	_fit_display()
	_refresh_label()

func _fit_display() -> void:
	# Use the actual pose, including the moving head, so a bow can't push
	# the muzzle through the pedestal. Static displays only need one fit.
	var bounds := RoomEconomy.model_bounds(gun, Transform3D(gun.basis, Vector3.ZERO))
	var center := bounds.get_center()
	_visual_center = gun.basis.inverse() * center
	var bottom := STAND_HEIGHT + 0.05
	_gun_base_y = bottom - bounds.position.y
	gun.position = Vector3(-center.x, _gun_base_y, -center.z)
	_label.position.y = maxf(2.0, bottom + bounds.size.y + 0.2)

func _refresh_label() -> void:
	_label.text = "%s\n%s · %s\n%.0f damage · %.2fs · %d/%d ammo" % [gun.stats.gun_name, GunTypes.get_rarity_name(gun.stats.rarity), GunTypes.get_type_name(gun.stats.gun_type), gun.stats.get_scaled_damage(), gun.stats.fire_rate, gun.current_ammo, gun.get_magazine_size()]
	_label.modulate = GunTypes.RARITY_COLORS[gun.stats.rarity]
