class_name HudObjective
extends Control

## Unified one-line top-left objective for every chapter plus the shared
## 20x20 top-right phase icon.
##
## Approved layout (dlc/PRESENTATION_SYSTEM.md, 2026-11-27):
##   one row at y = 6: chapter name 12 px warm white, then one objective line
##   12 px gold.  An event replaces the objective line and cross-fades in / out
##   over 0.15 s.  The right-top read is one 20x20 gold-sun / cyan-moon icon on
##   a dark plate with no "相 / 辉相 / 澜相" text.  There is no panel and no
##   second event row.
##
## 2026-12-05 readability pass (user-approved revision):
##   the permanent chapter + objective row gets no plate of any kind.  A single
##   full-width top scrim (alpha 0.22 at y=0, fades to 0 by y=26) gives the row
##   contrast without drawing an edge.  Only a transient event gets a soft
##   horizontal gradient behind its own 12 px text: text width + 12 px, 18 px
##   high, max alpha 0.45, 4 px fade at each side.  The scrim and the event
##   backing share the same 0.15 s fade as the copy; no hard rectangle exists.
##   Events are queued (max 3 pending), merged when the same copy repeats and
##   held for at least 1.2 s so fast calls cannot flash past.
##
## Presentation references (opened 2026-12-05):
##   The Last of Us Part II official accessibility subtitle screenshot:
##   a tight dark plate behind the line proves the contrast need, but its hard
##   rectangle is deliberately NOT copied.  The gradient scrim treatment comes
##   from the user's approved revision; only the no-border contrast function is
##   borrowed.  No third-party pixels, palette or layout enter the game.

const VIEW_WIDTH: float = 640.0
const ROW_Y: float = 6.0
const ROW_HEIGHT: float = 16.0
const CHAPTER_X: float = 12.0
const OBJECTIVE_GAP: float = 10.0
const TEXT_RIGHT_EDGE: float = 600.0
const FONT_SIZE: int = 12
const OUTLINE_SIZE: int = 1
const ICON_POSITION: Vector2 = Vector2(610.0, 4.0)
const ICON_SIZE: Vector2 = Vector2(20.0, 20.0)
const EVENT_FADE: float = 0.15
const FONT_PATH: String = "res://assets/fonts/tutorial_zh.ttf"

## A full-width, borderless scrim behind the top row.  It is part of the same
## vignette language as the screen corners, not a HUD plate.
const TOP_SCRIM_HEIGHT: float = 26.0
const TOP_SCRIM_ALPHA: float = 0.22
## Only events get a local soft backing.  Four pixels fade at each side and
## four pixels feather the top/bottom so the 18 px strip never reads as a box.
const EVENT_BACKING_WIDTH_PAD: float = 12.0
const EVENT_BACKING_HEIGHT: float = 18.0
const EVENT_BACKING_ALPHA: float = 0.45
const EVENT_BACKING_EDGE_FADE: float = 4.0
## The task names the 4 px side fade; the same soft treatment is also applied
## vertically over 4 px so the 18 px strip cannot read as a hard-edged bar.
const EVENT_BACKING_VERTICAL_FADE: float = 4.0
const EVENT_MAX_WIDTH: float = 360.0
const EVENT_MIN_DURATION: float = 1.2
const EVENT_MAX_DURATION: float = 2.6
const EVENT_QUEUE_MAX: int = 3

const TEXT_WARM: Color = Color("#e8e2d5")
const GOLD: Color = Color("#f4cd63")
const CYAN: Color = Color("#5fe1e6")
const OUTLINE_DARK: Color = Color(0.006, 0.014, 0.018, 0.96)
const BACKING_RGB: Color = Color(0.006, 0.014, 0.018)

enum EventPhase {
	IDLE,
	ACTIVE,
	OUT,
}

var _font: Font
var _chapter_label: Label
var _objective_label: Label
var _event_label: Label
var _event_backing: TextureRect
var _icon: PolarityPhaseIcon
var _chapter_text: String = ""
var _objective_raw: String = ""
var _display_objective: String = ""
var _event_text: String = ""
## Last non-empty event copy accepted by show_event(), kept for copy/parity
## checks even after a modal page clears the visible line.  It is diagnostic
## only and never drives rendering.
var _last_event_text: String = ""
var _event_left: float = 0.0
var _event_hold: float = 0.0
var _event_phase: int = EventPhase.IDLE
var _event_queue: Array[Dictionary] = []
var _dropped_event_count: int = 0
var _event_tween: Tween
var _fade_tween: Tween
var _positive: bool = true
var _built: bool = false
var _chrome_visible: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(VIEW_WIDTH, 22.0)
	size = Vector2(VIEW_WIDTH, 22.0)
	_build()
	_apply_all()
	set_process(false)


func _process(delta: float) -> void:
	if _event_left <= 0.0:
		return
	_event_left = maxf(_event_left - delta, 0.0)
	if _event_left <= 0.0:
		_start_event_out()


func configure(chapter_text: String, objective_text: String, font: Font = null) -> void:
	_chapter_text = chapter_text
	_objective_raw = objective_text
	_display_objective = _display_of(objective_text)
	if font != null:
		_font = font
	if _built:
		_apply_all()


func set_chapter(chapter_text: String) -> void:
	_chapter_text = chapter_text
	if _chapter_label != null:
		_chapter_label.text = chapter_text
		_layout_labels()


func set_objective(objective_text: String) -> void:
	_objective_raw = objective_text
	_display_objective = _display_of(objective_text)
	if _objective_label != null and _event_phase == EventPhase.IDLE:
		_objective_label.text = _display_objective


## Event replaces the objective line for the whole duration.  The swap is a
## 0.15 s cross-fade; it never grows a second row.
##
## Calls made while a previous event is still visible are queued (three pending
## at most) instead of overwriting it.  Identical consecutive copy is merged.
## The optional `duration` is raised to EVENT_MIN_DURATION, so a burst of calls
## can never make one line flash past in a few frames.
## `replace` is for a state line that must not wait behind older hints (a
## checkpoint confirmation, a new attack warning).  The default keeps the
## short queue that prevents event rows from flashing frame by frame.
func show_event(
	text_value: String, duration: float = 1.5, replace: bool = false
) -> void:
	if _event_label == null:
		return
	if text_value.is_empty():
		clear_event()
		return
	if replace:
		_last_event_text = text_value
		clear_event()
		_begin_event(text_value, _event_duration(duration))
		return
	# Same copy as the line already on screen, or as the tail of the queue,
	# merges into that entry instead of appearing twice.
	if _event_phase != EventPhase.IDLE and text_value == _event_text:
		return
	if not _event_queue.is_empty():
		var tail: Dictionary = _event_queue.back()
		if text_value == String(tail.get("text", "")):
			return
	_last_event_text = text_value
	# While a recovery cover/modal page hides the chrome, an event still has to
	# survive: the trial failure line is produced inside the recovery cover and
	# must appear when the row returns.  It waits here; a real page close already
	# cleared the queue, so it cannot resurrect an older line.
	if _event_phase != EventPhase.IDLE or not _chrome_visible:
		# Three pending lines are the cap.  When a fourth arrives, discard the
		# OLDEST pending hint instead of the new one: a burst at an arena door
		# must not silently lose the boss-wake line behind older tutorial copy.
		if _event_queue.size() >= EVENT_QUEUE_MAX:
			_event_queue.pop_front()
			_dropped_event_count += 1
		_event_queue.append({
			"text": text_value,
			"duration": _event_duration(duration),
		})
		return
	_begin_event(text_value, _event_duration(duration))


## Immediate reset used by clear_event and by every modal close.  It kills the
## queue too, so a page that was opened during a burst cannot replay stale
## hints when it closes.
func clear_event() -> void:
	_kill_event_tween()
	_event_queue.clear()
	_event_phase = EventPhase.IDLE
	_event_text = ""
	_event_left = 0.0
	_event_hold = 0.0
	if _event_label != null:
		_event_label.visible = false
		_event_label.modulate.a = 0.0
	if _event_backing != null:
		_event_backing.visible = false
		_event_backing.modulate.a = 0.0
	if _objective_label != null:
		_objective_label.text = _display_objective
		_objective_label.modulate.a = 1.0
	set_process(false)


func _begin_event(text_value: String, duration: float) -> void:
	_kill_event_tween()
	_event_phase = EventPhase.ACTIVE
	_event_text = text_value
	_event_hold = duration
	_event_left = duration
	_event_label.text = text_value
	_event_label.visible = true
	_event_label.modulate.a = 0.0
	_update_event_backing()
	_event_backing.visible = true
	_event_backing.modulate.a = 0.0
	_event_tween = _make_tween()
	_event_tween.set_parallel(true)
	# The objective line is already at 0 when this follows another event; a
	# first event still cross-fades it out over the same 0.15 s.
	if _objective_label.modulate.a > 0.0:
		_event_tween.tween_property(_objective_label, "modulate:a", 0.0, EVENT_FADE)
	_event_tween.tween_property(_event_label, "modulate:a", 1.0, EVENT_FADE)
	_event_tween.tween_property(_event_backing, "modulate:a", 1.0, EVENT_FADE)
	set_process(true)


func _start_event_out() -> void:
	if _event_phase != EventPhase.ACTIVE:
		return
	_event_phase = EventPhase.OUT
	_event_left = 0.0
	set_process(false)
	_kill_event_tween()
	_event_tween = _make_tween()
	_event_tween.set_parallel(true)
	_event_tween.tween_property(_event_label, "modulate:a", 0.0, EVENT_FADE)
	_event_tween.tween_property(_event_backing, "modulate:a", 0.0, EVENT_FADE)
	# When another event is waiting, keep the objective hidden between the two
	# event lines; only restore it after the queue is empty.
	if _event_queue.is_empty():
		_event_tween.tween_property(_objective_label, "modulate:a", 1.0, EVENT_FADE)
	_event_tween.chain().tween_callback(_on_event_out_finished)


func _on_event_out_finished() -> void:
	if _event_phase != EventPhase.OUT:
		return
	# This callback is the owner of the finished tween; clear the reference
	# before starting the next event so _begin_event does not kill itself.
	_event_tween = null
	if _event_label != null:
		_event_label.visible = false
		_event_label.modulate.a = 0.0
	if _event_backing != null:
		_event_backing.visible = false
		_event_backing.modulate.a = 0.0
	if not _event_queue.is_empty():
		var next: Dictionary = _event_queue.pop_front()
		_begin_event(
			String(next.get("text", "")),
			float(next.get("duration", EVENT_MIN_DURATION))
		)
		return
	_restore_objective()


func _restore_objective() -> void:
	_event_phase = EventPhase.IDLE
	_event_text = ""
	_event_left = 0.0
	_event_hold = 0.0
	if _event_label != null:
		_event_label.visible = false
		_event_label.modulate.a = 0.0
	if _event_backing != null:
		_event_backing.visible = false
		_event_backing.modulate.a = 0.0
	if _objective_label != null:
		_objective_label.text = _display_objective
		_objective_label.modulate.a = 1.0
	set_process(false)


func _event_duration(value: float) -> float:
	return clampf(value, EVENT_MIN_DURATION, EVENT_MAX_DURATION)


## Called when chrome returns after a recovery cover.  A real modal close
## cleared the queue in set_chrome_visible(false); only copy produced while the
## row was hidden remains here, in arrival order.
func _resume_queued_event() -> void:
	if not _chrome_visible or not visible or _event_phase != EventPhase.IDLE:
		return
	if _event_queue.is_empty():
		return
	var next: Dictionary = _event_queue.pop_front()
	_begin_event(
		String(next.get("text", "")),
		float(next.get("duration", EVENT_MIN_DURATION))
	)


func set_polarity(positive: bool) -> void:
	_positive = positive
	if _icon != null:
		_icon.set_positive(positive)


## Modal pages hide the whole chapter/objective/event/icon row.  Restoring it
## fades back in over 0.15 s; focus and input never wait on the tween.
func set_chrome_visible(value: bool) -> void:
	if _chrome_visible == value:
		return
	_chrome_visible = value
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if not value:
		# A modal page owns the screen.  Drop the running event and every queued
		# line immediately so closing the page never replays a stale hint.
		clear_event()
		visible = false
		return
	visible = true
	modulate.a = 0.0
	_fade_tween = _make_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, EVENT_FADE)
	_resume_queued_event()


func fade_in(duration: float = EVENT_FADE) -> void:
	# A caller may have just revealed the chrome with the default 0.15 s and then
	# asks for a custom duration (the L1 opening hand-off uses 0.25 s). Kill the
	# first tween so the requested duration is the one that actually runs.
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	visible = true
	modulate.a = 0.0
	_fade_tween = _make_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, duration)
	_resume_queued_event()


func is_chrome_visible() -> bool:
	return _chrome_visible and visible


func _build() -> void:
	if _built:
		return
	_built = true
	if _font == null:
		_font = _load_font()
	# Added before the labels so it always draws behind the event copy only.
	# It is not the permanent objective plate: it exists only while an event
	# owns the row and is resized to that event's measured text width.
	_event_backing = TextureRect.new()
	_event_backing.name = "EventBacking"
	_event_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_backing.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_event_backing.visible = false
	_event_backing.modulate.a = 0.0
	add_child(_event_backing)
	_chapter_label = _make_label()
	_chapter_label.name = "ChapterLabel"
	add_child(_chapter_label)
	_objective_label = _make_label()
	_objective_label.name = "ObjectiveLabel"
	add_child(_objective_label)
	_event_label = _make_label()
	_event_label.name = "EventLabel"
	_event_label.visible = false
	_event_label.modulate.a = 0.0
	add_child(_event_label)
	_icon = PolarityPhaseIcon.new()
	_icon.name = "AffinityIcon"
	_icon.position = ICON_POSITION
	_icon.size = ICON_SIZE
	_icon.custom_minimum_size = ICON_SIZE
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_icon.set_positive(_positive)


func _make_label() -> Label:
	var label: Label = Label.new()
	label.position = Vector2.ZERO
	label.size = Vector2(TEXT_RIGHT_EDGE - CHAPTER_X, ROW_HEIGHT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _font != null:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	return label


func _apply_all() -> void:
	if _chapter_label == null:
		return
	_chapter_label.text = _chapter_text
	_chapter_label.add_theme_color_override("font_color", TEXT_WARM)
	_objective_label.text = _display_objective
	_objective_label.add_theme_color_override("font_color", GOLD)
	_event_label.add_theme_color_override("font_color", GOLD)
	_layout_labels()


## The objective starts after the real measured chapter width, so every chapter
## gets the same 10 px separation without a second line or a fixed column.
func _layout_labels() -> void:
	if _chapter_label == null:
		return
	var chapter_width: float = _measure(_chapter_text)
	var chapter_rect_width: float = minf(chapter_width + 2.0, TEXT_RIGHT_EDGE - CHAPTER_X)
	_chapter_label.position = Vector2(CHAPTER_X, ROW_Y)
	_chapter_label.size = Vector2(chapter_rect_width, ROW_HEIGHT)
	var objective_x: float = CHAPTER_X + chapter_rect_width + OBJECTIVE_GAP
	var objective_width: float = maxf(TEXT_RIGHT_EDGE - objective_x, 40.0)
	_objective_label.position = Vector2(objective_x, ROW_Y)
	_objective_label.size = Vector2(objective_width, ROW_HEIGHT)
	_event_label.position = Vector2(objective_x, ROW_Y)
	# Event copy is allowed to use less of the row: past 360 px it is trimmed
	# with the existing ellipsis instead of running toward the phase icon.
	_event_label.size = Vector2(
		minf(objective_width, EVENT_MAX_WIDTH), ROW_HEIGHT
	)
	if _event_phase != EventPhase.IDLE:
		_update_event_backing()


## A borderless top scrim, the same "light" language as the screen vignette.
## Full width, alpha 0.22 at y=0, fading to zero at y=26.  Because it is a
## vertex-coloured quad it has no visible boundary and no panel edge.
func _draw() -> void:
	var top: Color = Color(
		BACKING_RGB.r, BACKING_RGB.g, BACKING_RGB.b, TOP_SCRIM_ALPHA
	)
	var bottom: Color = Color(BACKING_RGB.r, BACKING_RGB.g, BACKING_RGB.b, 0.0)
	draw_polygon(
		PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(VIEW_WIDTH, 0.0),
			Vector2(VIEW_WIDTH, TOP_SCRIM_HEIGHT),
			Vector2(0.0, TOP_SCRIM_HEIGHT),
		]),
		PackedColorArray([top, top, bottom, bottom])
	)


## Resize and rebuild the transient event backing from the actual rendered
## width of this event.  The texture bakes the 4 px side fades and 4 px vertical
## feather at max alpha 0.45; modulate.a only carries the 0.15 s fade.
func _update_event_backing() -> void:
	if _event_backing == null:
		return
	if _event_phase == EventPhase.IDLE or _event_text.is_empty():
		_event_backing.visible = false
		return
	var visible_text_width: float = minf(_measure(_event_text), _event_label.size.x)
	var pixel_width: int = maxi(
		int(ceilf(visible_text_width)) + int(EVENT_BACKING_WIDTH_PAD),
		int(EVENT_BACKING_WIDTH_PAD) + 1
	)
	var pixel_height: int = int(EVENT_BACKING_HEIGHT)
	_event_backing.position = Vector2(
		roundf(_event_label.position.x - EVENT_BACKING_WIDTH_PAD * 0.5),
		roundf(_event_label.position.y + (ROW_HEIGHT - EVENT_BACKING_HEIGHT) * 0.5)
	)
	_event_backing.size = Vector2(float(pixel_width), float(pixel_height))
	_event_backing.texture = _make_event_backing_texture(pixel_width, pixel_height)
	_event_backing.visible = true


func _make_event_backing_texture(pixel_width: int, pixel_height: int) -> ImageTexture:
	var image: Image = Image.create(
		pixel_width, pixel_height, false, Image.FORMAT_RGBA8
	)
	for y: int in range(pixel_height):
		var vertical: float = _edge_fade_factor(
			y, pixel_height, EVENT_BACKING_VERTICAL_FADE
		)
		for x: int in range(pixel_width):
			var horizontal: float = _edge_fade_factor(
				x, pixel_width, EVENT_BACKING_EDGE_FADE
			)
			var alpha: float = EVENT_BACKING_ALPHA * horizontal * vertical
			image.set_pixel(x, y, Color(
				BACKING_RGB.r, BACKING_RGB.g, BACKING_RGB.b, alpha
			))
	return ImageTexture.create_from_image(image)


## 0 at the outer pixel, 1 once the fade distance is reached.  Smoothstep keeps
## the side and top/bottom ends from showing a line where the ramp begins.
func _edge_fade_factor(index: int, total: int, fade: float) -> float:
	if fade <= 0.0 or total <= 1:
		return 1.0
	var from_start: float = float(index) / fade
	var from_end: float = float(total - 1 - index) / fade
	var t: float = clampf(minf(from_start, from_end), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _measure(text_value: String) -> float:
	if _font == null or text_value.is_empty():
		return 0.0
	return ceilf(_font.get_string_size(
		text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE
	).x)


func _load_font() -> Font:
	return UiFont.get_font()


func _make_tween() -> Tween:
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return tween


func _kill_event_tween() -> void:
	if _event_tween != null and _event_tween.is_valid():
		_event_tween.kill()
	_event_tween = null


## Visible copy drops the old "任务：" / "目标：" prefixes so the one line starts
## with the actionable words.  Callers keep their compatibility strings.
func _display_of(text_value: String) -> String:
	var text: String = text_value
	for prefix: String in ["任务：", "目标：", "任务:", "目标:"]:
		if text.begins_with(prefix):
			text = text.substr(prefix.length())
			break
	return text.strip_edges()


# --- compatibility accessors (old CompactLevelHeader callers/tests) ---------

func get_title_text() -> String:
	return _chapter_text


func get_subtitle_text() -> String:
	return _objective_raw


func get_objective_text() -> String:
	return _objective_raw


func get_display_objective_text() -> String:
	return _display_objective


func get_event_text() -> String:
	return _event_text


## The most recent non-empty copy passed to show_event().  Unlike
## get_event_text(), this survives a modal close that clears the live row; it
## exists so copy/parity tests can still assert what the chapter produced.
func get_last_event_text() -> String:
	return _last_event_text


func is_event_visible() -> bool:
	return (
		_event_label != null
		and _event_label.visible
		and _event_phase != EventPhase.IDLE
	)


## How long the current event is held at full copy before its 0.15 s fade-out.
## Always >= EVENT_MIN_DURATION.
func get_event_hold_duration() -> float:
	return _event_hold


func get_pending_event_count() -> int:
	return _event_queue.size()


func get_pending_event_texts() -> Array[String]:
	var result: Array[String] = []
	for entry: Dictionary in _event_queue:
		result.append(String(entry.get("text", "")))
	return result


func get_dropped_event_count() -> int:
	return _dropped_event_count


func get_event_rect() -> Rect2:
	if _event_label == null:
		return Rect2()
	return Rect2(_event_label.position, _event_label.size)


func get_event_backing_rect() -> Rect2:
	if _event_backing == null or not _event_backing.visible:
		return Rect2()
	return Rect2(_event_backing.position, _event_backing.size)


func is_event_backing_visible() -> bool:
	return (
		_event_backing != null
		and _event_backing.visible
		and _event_phase != EventPhase.IDLE
	)


func get_event_backing_peak_alpha() -> float:
	return EVENT_BACKING_ALPHA


func get_event_backing_opacity() -> float:
	if _event_backing == null:
		return 0.0
	return _event_backing.modulate.a


func get_top_scrim_height() -> float:
	return TOP_SCRIM_HEIGHT


## Linear alpha of the borderless top scrim at a local y.  This is the value the
## vertex-coloured quad interpolates, exposed for headless acceptance checks.
func get_top_scrim_alpha_at(local_y: float) -> float:
	if local_y < 0.0 or local_y >= TOP_SCRIM_HEIGHT:
		return 0.0
	return TOP_SCRIM_ALPHA * (1.0 - local_y / TOP_SCRIM_HEIGHT)


func get_affinity_text() -> String:
	return "辉相" if _positive else "澜相"


func get_affinity_color() -> Color:
	return GOLD if _positive else CYAN


func get_phase_icon() -> PolarityPhaseIcon:
	return _icon


func get_phase_kind() -> String:
	return _icon.get_kind() if _icon != null else ("sun" if _positive else "moon")


func get_phase_color() -> Color:
	return _icon.get_phase_color() if _icon != null else (GOLD if _positive else CYAN)


func get_icon_size() -> Vector2:
	return ICON_SIZE


func get_icon_rect() -> Rect2:
	return Rect2(ICON_POSITION, ICON_SIZE)


func get_affinity_rect() -> Rect2:
	return get_icon_rect()


func get_title_rect() -> Rect2:
	return Rect2(_chapter_label.position, _chapter_label.size)


func get_subtitle_rect() -> Rect2:
	return Rect2(_objective_label.position, _objective_label.size)


func get_header_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(VIEW_WIDTH, 22.0))


func is_phase_text_visible() -> bool:
	return false


func has_panel() -> bool:
	return false


func is_mouse_ignored() -> bool:
	return (
		mouse_filter == Control.MOUSE_FILTER_IGNORE
		and _chapter_label.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and _objective_label.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and _event_label.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and _event_backing.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and _icon.mouse_filter == Control.MOUSE_FILTER_IGNORE
	)


func get_label_font_sizes() -> Array[int]:
	var sizes: Array[int] = []
	for node: Node in find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label != null and label.visible:
			sizes.append(label.get_theme_font_size("font_size"))
	return sizes


## Old name kept for the HUDs that hide the old talisman icon.  There is no
## separate texture; every chapter now uses the same drawn PolarityPhaseIcon.
func get_icon_texture_path() -> String:
	return ""


func get_icon_texture() -> Texture2D:
	return null


func get_icon_source_size() -> Vector2:
	return ICON_SIZE
