class_name MirrorReturnFX
extends Node2D

## The exit mirror used by the hidden side chapter's completion page.
##
## It deliberately redraws the same 40x64 double-faced mirror as the DLC3
## 镜面裂隙 entrance (`MirrorRiftGate`): two approved 48x48 face plates pasted
## 1:1, one gold/cyan eye, iron stand and crown.  The only new state is a
## 0.3 s fade-in and a one-shot elliptical ripple while the player walks in.
##
## The actual black fade and scene hand-off live in the chapter; this node owns
## no route or gameplay state so a failed scene change never leaves a portal.

const ART = preload("res://dlc/shared/side_route/mirror_face_art.gd")

const FADE_IN_TIME: float = 0.30
const WALK_TIME: float = 0.35
const FADE_OUT_TIME: float = 0.80
const RIPPLE_TIME: float = 0.35
## 40 x 64 footprint: x -20..20, y -64..0 at the floor.
const HEAD_CENTER: Vector2 = Vector2(0.0, -38.0)
const HEAD_SIZE: Vector2 = Vector2(32.0, 48.0)
const PLATE_CENTER_Y: float = -38.0
const EYE_SIZE: Vector2 = Vector2(18.0, 12.0)
const GOLD: Color = Color("#f4cd63")
const CYAN: Color = Color("#5fe1e6")
const PALE: Color = Color("#bcffff")
const IRON: Color = Color("#343c40")
const IRON_DARK: Color = Color("#161e22")
const INK: Color = Color("#0a1218")

var _time: float = 0.0
var _ripple: float = -1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 8
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_time += delta
	if _ripple >= 0.0:
		_ripple = minf(_ripple + delta / RIPPLE_TIME, 1.0)
		if _ripple >= 1.0:
			_ripple = -1.0
	queue_redraw()


func play_ripple() -> void:
	_ripple = 0.0
	queue_redraw()


func is_ripple_active() -> bool:
	return _ripple >= 0.0


func set_alpha(value: float) -> void:
	modulate.a = clampf(value, 0.0, 1.0)
	queue_redraw()


func get_alpha() -> float:
	return modulate.a


func get_mirror_size() -> Vector2:
	return Vector2(ART.PLATE_REGION_SIZE.x * 2.0, HEAD_SIZE.y + 16.0)


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.6)
	# Floor contact and stand.  This is the exact entrance silhouette.
	draw_rect(Rect2(-18.0, -1.0, 36.0, 1.0), Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(Rect2(-3.0, -14.0, 6.0, 7.0), IRON_DARK)
	draw_rect(Rect2(-2.0, -14.0, 4.0, 6.0), IRON)
	draw_rect(Rect2(-10.0, -8.0, 20.0, 3.0), IRON_DARK)
	draw_rect(Rect2(-9.0, -8.0, 18.0, 1.0), Color(IRON, 1.0).lightened(0.12))
	draw_rect(Rect2(-14.0, -5.0, 28.0, 5.0), IRON_DARK)
	draw_rect(Rect2(-13.0, -5.0, 26.0, 4.0), IRON)
	draw_rect(Rect2(-13.0, -5.0, 26.0, 1.0), Color(IRON, 1.0).lightened(0.18))
	draw_rect(Rect2(-11.0, -2.0, 22.0, 1.0), Color(INK, 0.65))
	draw_rect(Rect2(-4.0, -64.0, 8.0, 2.0), IRON_DARK)
	draw_rect(Rect2(-3.0, -64.0, 6.0, 1.0), Color(IRON, 1.0).lightened(0.16))

	ART.ellipse(self, HEAD_CENTER, HEAD_SIZE + Vector2(4.0, 4.0), IRON_DARK)
	ART.ellipse(self, HEAD_CENTER, HEAD_SIZE + Vector2(2.0, 2.0), IRON)
	ART.ellipse(self, HEAD_CENTER, HEAD_SIZE, Color("#0d1a1e"))
	ART.ellipse_arc(
		self, HEAD_CENTER, HEAD_SIZE + Vector2(3.0, 3.0), 0.95,
		Color(0.72, 0.82, 0.84, 0.34), -PI * 0.92, -PI * 0.10
	)
	ART.ellipse_arc(
		self, HEAD_CENTER, HEAD_SIZE + Vector2(3.0, 3.0), 0.55,
		Color(0.0, 0.0, 0.0, 0.42), PI * 0.06, PI * 0.94
	)

	draw_texture_rect_region(
		ART.GOLD_FACE,
		Rect2(-ART.PLATE_REGION_SIZE.x, PLATE_CENTER_Y - ART.PLATE_REGION_SIZE.y * 0.5,
			ART.PLATE_REGION_SIZE.x, ART.PLATE_REGION_SIZE.y),
		ART.GOLD_PLATE_REGION
	)
	draw_texture_rect_region(
		ART.CYAN_FACE,
		Rect2(0.0, PLATE_CENTER_Y - ART.PLATE_REGION_SIZE.y * 0.5,
			ART.PLATE_REGION_SIZE.x, ART.PLATE_REGION_SIZE.y),
		ART.CYAN_PLATE_REGION
	)
	draw_rect(
		Rect2(-0.5, PLATE_CENTER_Y - ART.PLATE_REGION_SIZE.y * 0.5 + 2.0,
			1.0, ART.PLATE_REGION_SIZE.y - 4.0),
		Color(INK, 0.55)
	)
	ART.ellipse_arc(
		self, HEAD_CENTER, HEAD_SIZE - Vector2(1.0, 1.0), 0.66,
		Color(PALE, 0.26 + 0.10 * pulse), 0.0, PI
	)
	ART.draw_eye(self, HEAD_CENTER, EYE_SIZE)
	draw_rect(Rect2(-13.0, -56.0, 3.0, 1.0), Color(PALE, 0.30))
	draw_rect(Rect2(-12.0, -55.0, 1.0, 1.0), Color(PALE, 0.16))

	if _ripple >= 0.0:
		_draw_ripple()


func _draw_ripple() -> void:
	for index: int in range(3):
		var progress: float = clampf(_ripple - float(index) * 0.14, 0.0, 1.0)
		if progress <= 0.0 or progress >= 1.0:
			continue
		var fade: float = pow(1.0 - progress, 1.35)
		var rx: float = 17.0 + 15.0 * progress
		var ry: float = 21.0 + 17.0 * progress
		var color: Color = Color(PALE, 0.72 * fade) if index == 0 else Color(
			GOLD if index % 2 == 0 else CYAN, 0.46 * fade
		)
		var segments: int = 44
		for step: int in range(segments):
			var angle: float = TAU * float(step) / float(segments)
			var point: Vector2 = Vector2(
				round(HEAD_CENTER.x + cos(angle) * rx),
				round(HEAD_CENTER.y + sin(angle) * ry)
			)
			draw_rect(Rect2(point, Vector2.ONE), color)
	if _ripple < 0.45:
		var flare: float = 1.0 - _ripple / 0.45
		ART.ellipse(
			self, HEAD_CENTER, Vector2(10.0, 8.0) * (0.4 + 0.6 * flare),
			Color(PALE, 0.42 * flare)
		)
