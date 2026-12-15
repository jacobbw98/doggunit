class_name PlayerHUD
extends CanvasLayer

const MINT := KennelUI.MINT
const GOLD := KennelUI.GOLD
const CREAM := KennelUI.CREAM
const PINK := Color("ff807b")
const DIM := Color("a8c6cd")
const TRACK := Color("385163")
const TYPES := [PINK, Color("ceacff"), Color("83dafb"), GOLD]

var player: CharacterBody3D
var weapon_manager: WeaponManager
var canvas := Control.new()
var panel := StyleBoxFlat.new()
var selected := StyleBoxFlat.new()
var font := ThemeDB.fallback_font
var previous_health: float
var trail_time := 0.
var previous_gun: Gun
var reload_progress := -1.
var reload_total := 0.
var kick := 0.
var hit_time := 0.
var hit_color := CREAM
var finishing_hit := false

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	weapon_manager = player.get_node("Camera3D/WeaponManager")
	previous_health = player.current_health
	panel.bg_color = Color("0d1c2bee")
	panel.border_color = Color("425868")
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(18)
	selected = panel.duplicate()
	selected.border_color = GOLD
	selected.bg_color = Color("352936f5")
	selected.set_border_width_all(3)
	canvas.name = "HUDContainer"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_hud)

func _observe(gun: Gun) -> void:
	if is_instance_valid(previous_gun):
		previous_gun.gun_fired.disconnect(_fired)
		previous_gun.gun_reloaded.disconnect(_loaded)
	previous_gun = gun
	kick = 0.
	if gun:
		gun.gun_fired.connect(_fired)
		gun.gun_reloaded.connect(_loaded)
	reload_total = 0.

func _fired() -> void:
	kick = 1.

func _loaded() -> void:
	var mix := get_tree().get_first_node_in_group("soundscape")
	if mix:
		mix.cue("ready")

func confirm_hit(finished: bool, cover: bool) -> void:
	# A finishing blow takes priority over another pellet in the same burst.
	if finishing_hit and hit_time > .13:
		return
	finishing_hit = finished
	hit_color = MINT if cover else (GOLD if finished else CREAM)
	hit_time = .26 if finished else .15
	canvas.queue_redraw()

func _process(delta: float) -> void:
	var gun := weapon_manager.get_current_gun()
	if gun != previous_gun:
		_observe(gun)
	reload_progress = -1.
	if gun and gun.is_reloading:
		var remaining := gun.reload_remaining + gun._reload_delay
		reload_total = maxf(reload_total,maxf(remaining,gun.reload_duration))
		reload_progress = clampf(1.-remaining/maxf(.001,reload_total),0.,1.)
	else:
		reload_total = 0.
	hit_time = maxf(0.,hit_time-delta)
	kick = maxf(0.,kick-delta*7.)
	if player.current_health < previous_health:
		trail_time += delta
		if trail_time > .18:
			previous_health = move_toward(previous_health,player.current_health,player.max_health*delta*.85)
	else:
		previous_health = player.current_health
		trail_time = 0.
	canvas.queue_redraw()

func _text(pos: Vector2, value: String, pixels: int, tint: Color, limit := -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(font,pos,value,align,limit,pixels,tint)

func _bar(at: Vector2, width: float, ratio: float, tint: Color, trail := 0.) -> void:
	var end := at+Vector2.RIGHT*width
	canvas.draw_line(at,end,TRACK,12.)
	if trail > ratio:
		canvas.draw_line(at,at.lerp(end,trail),PINK,12.)
	if ratio > 0.:
		canvas.draw_line(at,at.lerp(end,ratio),tint,12.)
	for i in range(1,10):
		var point := at.lerp(end,i*.1)
		canvas.draw_line(point-Vector2.DOWN*6,point+Vector2.DOWN*6,KennelUI.INK,3.)

func _paw(center: Vector2, color: Color) -> void:
	for sign_x in [-1,1]:
		canvas.draw_circle(center+Vector2(7*sign_x,-14),6.,color,true,-1.,true)
		canvas.draw_circle(center+Vector2(18*sign_x,-4),5.,color,true,-1.,true)
		canvas.draw_circle(center+Vector2(6*sign_x,10),8.,color,true,-1.,true)
	canvas.draw_circle(center+Vector2.DOWN*5,10.,color,true,-1.,true)

func _draw_hud() -> void:
	var extent := canvas.size
	var hp := clampf(float(player.current_health)/player.max_health,0.,1.)
	var tint := PINK if hp <= .25 else (GOLD if hp <= .5 else MINT)
	canvas.draw_style_box(panel,Rect2(28,26,408,86))
	_paw(Vector2(72,69),tint)
	_text(Vector2(113,63),"HEALTH",21,tint)
	_text(Vector2(201,64),"%d / %d" % [player.current_health,player.max_health],28,CREAM,212,HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(Vector2(114,85),296,hp,tint,clampf(previous_health/player.max_health,0.,1.))
	for i in weapon_manager.guns.size():
		var pup := weapon_manager.guns[i]
		var active := i == weapon_manager.current_gun_index
		var at := Vector2(extent.x*.5-279+i*190,extent.y-(104 if active else 96))
		canvas.draw_style_box(selected if active else panel,Rect2(at,Vector2(178,66)))
		var color: Color = TYPES[pup.stats.gun_type] if pup and pup.stats else DIM
		canvas.draw_circle(at+Vector2(28,33),16.,color,true,-1.,true)
		_text(at+Vector2(12,41),str(i+1),22,KennelUI.INK,32,HORIZONTAL_ALIGNMENT_CENTER)
		var title := "Empty"
		if pup and pup.stats:
			title = "Walkies" if pup.get_meta("on_walkies",false) else GunTypes.get_type_name(pup.stats.gun_type)
		_text(at+Vector2(52,41),title,19,CREAM if active else DIM,122)
	var gun := weapon_manager.get_current_gun()
	if gun and gun.stats:
		var at := extent-Vector2(364,137)
		canvas.draw_style_box(panel,Rect2(at,Vector2(336,109)))
		var ammo := float(gun.current_ammo)/maxi(1,gun.get_magazine_size())
		var color: Color = PINK if ammo < .2 else MINT
		var title := gun.stats.gun_name.to_upper()
		if gun.is_reloading:
			title = "RELOADING   %.1f s" % (gun.reload_remaining+gun._reload_delay)
			color = GOLD
		_text(at+Vector2(21,32),title,20,color,294)
		_text(at+Vector2(21,73),"%d / %d" % [gun.current_ammo,gun.get_magazine_size()],34,CREAM)
		if ammo < .35 and not gun.is_reloading:
			_text(at+Vector2(190,69),"R   RELOAD",19,PINK,124,HORIZONTAL_ALIGNMENT_RIGHT)
		_bar(at+Vector2(23,89),290,reload_progress if gun.is_reloading else ammo,color)
	if player.get_node("CrosshairUI").visible:
		_reticle(extent*.5)

func _stroke(a: Vector2,b: Vector2,tint: Color) -> void:
	canvas.draw_line(a,b,Color(KennelUI.INK,tint.a),6.,true)
	canvas.draw_line(a,b,tint,3.,true)

func _reticle(center: Vector2) -> void:
	canvas.draw_circle(center,4.,KennelUI.INK,true,-1.,true)
	canvas.draw_circle(center,2.4,CREAM,true,-1.,true)
	for i in 4:
		var ray := Vector2.RIGHT.rotated(i*PI*.5)
		_stroke(center+ray*(8.+kick*6.),center+ray*(16.+kick*6.),CREAM)
		if hit_time > 0.:
			var diagonal := ray.rotated(PI*.25)
			var reach := 31. if finishing_hit else 24.
			_stroke(center+diagonal*13.,center+diagonal*reach,Color(hit_color,minf(hit_time*12.,1.)))
	if reload_progress >= 0.:
		canvas.draw_arc(center,31.,0.,TAU,64,Color("152438da"),6.,true)
		canvas.draw_arc(center,31.,-PI*.5,TAU*reload_progress-PI*.5,64,GOLD,4.,true)
