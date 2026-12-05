extends Node

## Acceptance test for the shared HudObjective readability / queue pass.
##
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##     res://scripts/ui/tests/hud_objective_test.tscn
##
## Covers the 2026-12-05 revision:
##   - no permanent backing behind chapter + objective, only the 0.22 -> 0
##     borderless top scrim;
##   - a transient event backing sized to text width + 12 px, 18 px high,
##     4 px side fade, max alpha 0.45;
##   - event copy clipped at 360 px with ellipsis;
##   - four queued events play in order for >= 1.2 s each, duplicates merge,
##     and the fifth pending call is dropped;
##   - closing the chrome clears the event and every queued line immediately.

const CHAPTER: String = "测试章"
const OBJECTIVE: String = "目标：前往庭院出口"
const LONG_EVENT: String = (
	"同相无效 · 换相成异相再打核心 · 这是一条很长的测试事件文本用于检查省略号"
)

var _checks: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var header: HudObjective = HudObjective.new()
	header.name = "HudObjective"
	add_child(header)
	await get_tree().process_frame
	header.configure(CHAPTER, OBJECTIVE)
	await get_tree().process_frame

	await _test_layout_and_scrim(header)
	await _test_event_backing(header)
	await _test_queue(header)
	await _test_modal_clear(header)

	print("HUD_OBJECTIVE_TEST checks=%d failures=%d" % [_checks, _failures.size()])
	for failure: String in _failures:
		printerr("FAIL: " + failure)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, label: String, detail: String = "") -> void:
	_checks += 1
	var line: String = label + ("" if detail.is_empty() else " [" + detail + "]")
	if condition:
		print("PASS: " + line)
		return
	_failures.append(line)
	print("FAIL: " + line)


func _wait_process(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _test_layout_and_scrim(header: HudObjective) -> void:
	print("=== LAYOUT / TOP SCRIM ===")
	_check(header.get_title_text() == CHAPTER, "chapter copy is configured")
	_check(not header.has_panel(), "the header still owns no panel")
	_check(header.get_node_or_null("ObjectiveBacking") == null,
		"the permanent objective row has no backing node")
	_check(header.get_node_or_null("EventBacking") is TextureRect,
		"only the transient event backing exists")
	_check(header.get_header_rect().size.is_equal_approx(Vector2(640.0, 22.0)),
		"header layout height stays 22 px", str(header.get_header_rect()))
	_check(is_equal_approx(header.get_top_scrim_height(), 26.0),
		"top scrim reaches y=26")
	_check(is_equal_approx(header.get_top_scrim_alpha_at(0.0), 0.22),
		"top scrim starts at alpha 0.22")
	_check(is_equal_approx(header.get_top_scrim_alpha_at(13.0), 0.11),
		"top scrim halves at y=13")
	_check(is_equal_approx(header.get_top_scrim_alpha_at(26.0), 0.0),
		"top scrim is fully transparent at y=26")
	_check(not header.is_event_visible(), "no event is visible at rest")
	var event_label: Label = header.get_node("EventLabel") as Label
	_check(event_label.size.x <= 360.0 and is_equal_approx(event_label.size.x, 360.0),
		"event copy is clipped to 360 px", str(event_label.size))
	_check(event_label.get_theme_font_size("font_size") == 12,
		"event copy remains 12 px")
	_check(event_label.get_theme_constant("outline_size") == 1,
		"event copy keeps its 1 px dark outline")
	_check(event_label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS,
		"event copy trims with an ellipsis")
	_check(header.get_event_backing_rect() == Rect2(),
		"no event backing exists while idle")
	_check(header.get_pending_event_count() == 0, "queue starts empty")


func _test_event_backing(header: HudObjective) -> void:
	print("=== EVENT SOFT BACKING ===")
	header.show_event("短", 1.0)
	var event_label: Label = header.get_node("EventLabel") as Label
	var short_rect: Rect2 = header.get_event_backing_rect()
	var expected_width: float = ceilf(UiFont.get_font().get_string_size(
		"短", HORIZONTAL_ALIGNMENT_LEFT, -1, HudObjective.FONT_SIZE
	).x) + 12.0
	_check(header.is_event_visible(), "event becomes visible")
	_check(header.get_event_hold_duration() == HudObjective.EVENT_MIN_DURATION,
		"short duration is raised to 1.2 s",
		str(header.get_event_hold_duration()))
	_check(header.is_event_backing_visible(), "event soft backing is visible")
	_check(is_equal_approx(short_rect.size.y, 18.0),
		"event backing is 18 px high", str(short_rect.size))
	_check(is_equal_approx(short_rect.size.x, expected_width),
		"event backing is text width + 12 px",
		"%.1f / %.1f" % [short_rect.size.x, expected_width])
	_check(is_equal_approx(short_rect.position.x, event_label.position.x - 6.0),
		"event backing extends 6 px before the copy", str(short_rect.position))
	_check(short_rect.end.x <= 640.0, "event backing stays inside the viewport")
	_check(is_equal_approx(header.get_event_backing_peak_alpha(), 0.45),
		"event backing peaks at alpha 0.45")
	_check(header.get_event_backing_opacity() < 1.0,
		"event backing starts its fade", "%.3f" % header.get_event_backing_opacity())
	await _wait_seconds(0.18)
	_check(header.get_event_backing_opacity() > 0.98,
		"event backing fade settles", "%.3f" % header.get_event_backing_opacity())

	header.clear_event()
	await _wait_process(1)
	header.show_event(LONG_EVENT, 1.0)
	_check(header.get_pending_event_count() == 0,
		"the long event is active, not queued")
	var long_rect: Rect2 = header.get_event_backing_rect()
	_check(is_equal_approx(event_label.size.x, 360.0),
		"long event copy is clipped to 360 px")
	_check(event_label.text == LONG_EVENT,
		"the label keeps the full copy and trims visually")
	_check(long_rect.size.x <= 372.0,
		"long event backing never exceeds text 360 + 12 px",
		str(long_rect.size))
	_check(long_rect.size.x > short_rect.size.x,
		"event backing width follows the copy length",
		"%.1f > %.1f" % [long_rect.size.x, short_rect.size.x])
	_check(long_rect.end.x <= 640.0, "long event backing stays inside the viewport")

	header.clear_event()
	await _wait_process(1)
	_check(not header.is_event_visible(), "clear_event hides the event immediately")
	_check(not header.is_event_backing_visible(), "clear_event hides the soft backing")
	_check(header.get_pending_event_count() == 0, "clear_event empties the queue")
	_check(is_equal_approx(header.get_node("ObjectiveLabel").modulate.a, 1.0),
		"clear_event restores the permanent objective")


func _test_queue(header: HudObjective) -> void:
	print("=== EVENT QUEUE / MINIMUM HOLD ===")
	header.clear_event()
	var dropped_before: int = header.get_dropped_event_count()

	# Four distinct lines, each repeated once.  Four calls fit one active plus
	# three pending; the duplicate calls merge instead of filling the queue.
	header.show_event("事件一", 1.0)
	header.show_event("事件一", 1.0)
	header.show_event("事件二", 1.0)
	header.show_event("事件二", 1.0)
	header.show_event("事件三", 1.0)
	header.show_event("事件四", 1.0)

	_check(header.get_event_text() == "事件一", "the first event starts immediately")
	_check(header.get_pending_event_count() == 3,
		"three more events wait in the queue",
		str(header.get_pending_event_count()))
	_check(header.get_dropped_event_count() == dropped_before,
		"four distinct events plus duplicates do not overflow the queue")
	_check(header.get_event_hold_duration() == 1.2,
		"queued event duration is also raised to 1.2 s",
		str(header.get_event_hold_duration()))

	var order: Array[String] = [header.get_event_text()]
	var durations: Array[float] = []
	var current_text: String = header.get_event_text()
	var started_ms: int = Time.get_ticks_msec()
	var last_change_ms: int = started_ms
	var deadline_ms: int = started_ms + 15000
	while Time.get_ticks_msec() < deadline_ms:
		await get_tree().process_frame
		var text: String = header.get_event_text()
		if text == current_text:
			continue
		var now_ms: int = Time.get_ticks_msec()
		durations.append(float(now_ms - last_change_ms) / 1000.0)
		last_change_ms = now_ms
		current_text = text
		if not text.is_empty():
			order.append(text)
		if text.is_empty() and not header.is_event_visible():
			break

	_check(order == ["事件一", "事件二", "事件三", "事件四"],
		"four events play in order with duplicates merged", str(order))
	_check(durations.size() == 4, "four display spans were measured",
		str(durations))
	var min_span: float = 1000.0
	for span: float in durations:
		min_span = minf(min_span, span)
	_check(durations.size() == 4 and min_span >= 1.2,
		"every event is displayed for at least 1.2 s",
		"min=%.3f spans=%s" % [min_span, str(durations)])
	_check(header.get_pending_event_count() == 0,
		"the queue drains completely")
	_check(not header.is_event_visible(), "the event row returns to the objective")
	_check(not header.is_event_backing_visible(), "the soft backing is gone")
	_check(header.get_event_text().is_empty(), "no event copy remains")
	_check(is_equal_approx(header.get_node("ObjectiveLabel").modulate.a, 1.0),
		"the permanent objective is restored")

	# Overflow keeps the newest three pending lines, not the oldest.  A burst
	# at an arena door must not lose the boss-wake copy behind tutorial hints.
	var dropped_before_overflow: int = header.get_dropped_event_count()
	header.show_event("溢出一", 1.0)
	header.show_event("溢出二", 1.0)
	header.show_event("溢出三", 1.0)
	header.show_event("溢出四", 1.0)
	header.show_event("溢出五", 1.0)
	_check(header.get_event_text() == "溢出一", "overflow still starts the first line")
	_check(header.get_pending_event_texts() == ["溢出三", "溢出四", "溢出五"],
		"overflow drops the oldest pending line and keeps the newest three",
		str(header.get_pending_event_texts()))
	_check(header.get_dropped_event_count() - dropped_before_overflow == 1,
		"one older pending line was discarded",
		str(header.get_dropped_event_count() - dropped_before_overflow))
	header.clear_event()


func _test_modal_clear(header: HudObjective) -> void:
	print("=== MODAL CLOSE CLEARS EVENT + QUEUE ===")
	header.clear_event()
	header.show_event("模态前事件", 1.0)
	header.show_event("排队一", 1.0)
	header.show_event("排队二", 1.0)
	await _wait_process(2)
	_check(header.get_pending_event_count() == 2, "two events are waiting before close")

	header.set_chrome_visible(false)
	_check(not header.visible and not header.is_chrome_visible(),
		"modal close hides the whole top row immediately")
	_check(header.get_event_text().is_empty(), "modal close hides the event copy")
	_check(header.get_pending_event_count() == 0, "modal close clears the queue")
	_check(not header.get_node("EventLabel").visible, "event label is hidden")
	_check(not header.is_event_backing_visible(), "event soft backing is hidden")

	# The trial failure line is produced under the recovery cover.  New copy
	# made while the row is hidden waits for the row to return instead of being
	# lost; the stale queue from before the close is already gone.
	header.show_event("隐藏期间事件", 1.0)
	_check(header.get_event_text().is_empty(),
		"event copy stays hidden while the chrome is hidden")
	_check(header.get_pending_event_count() == 1,
		"new copy produced under the cover waits for the row")

	header.set_chrome_visible(true)
	await _wait_seconds(0.2)
	_check(header.is_chrome_visible(), "closing the modal restores the chrome")
	_check(header.get_event_text() == "隐藏期间事件",
		"the waiting event appears when the row returns",
		header.get_event_text())
	_check(header.is_event_backing_visible(),
		"the waiting event brings its soft backing back")
	_check(header.get_pending_event_count() == 0,
		"the waiting event drains the queue")
	header.clear_event()
