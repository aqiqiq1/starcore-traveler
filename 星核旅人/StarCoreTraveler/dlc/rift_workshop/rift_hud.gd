class_name RiftWorkshopHUD
extends CanvasLayer

## Small rift-workshop HUD.
##
## One top-left chapter/objective row, shared 20x20 phase icon, fixed lower-left
## red health bar, and the shared 360x16 double-mirror boss bar.  Events replace
## the objective with a 0.15 s cross-fade; there is no second event line.  The
## recovery cover, completion page and four-item pause page hide the chrome.
## Every colour, the 12 px project font and PixelMenuButton are the project ones.
## Both modal pages use the shared UiReveal (0.18 s open / 0.12 s close).

signal resume_requested
signal restart_requested
signal title_requested
signal quit_requested
## Emitted by the completion page's primary row only while this chapter was
## entered from a hidden in-level entrance.  Normal title entry keeps
## title_requested.
signal mainline_requested

const VIEW_SIZE: Vector2 = Vector2(640.0, 360.0)
const GOLD: Color = Color("#f4cd63")
const CYAN: Color = Color("#5fe1e6")
const TEXT: Color = Color("#e7eceb")
const MUTED: Color = Color("#a4b3be")
const DIM: Color = Color("#728889")
const PANEL_BG: Color = Color(0.014, 0.032, 0.040, 0.97)
const PANEL_BORDER: Color = Color(0.45, 0.66, 0.63, 0.9)
const FONT_PATH: String = "res://assets/fonts/tutorial_zh.ttf"
const TITLE: String = "裂隙工坊"
const DEFAULT_OBJECTIVE: String = "目标：送星核入仓，为月门供电"
const PAUSE_PANEL_POSITION: Vector2 = Vector2(140.0, 56.0)
const PAUSE_PANEL_SIZE: Vector2 = Vector2(360.0, 236.0)
const COMPLETION_PANEL_POSITION: Vector2 = Vector2(120.0, 75.0)
const COMPLETION_PANEL_SIZE: Vector2 = Vector2(400.0, 210.0)
const GAME_OVER_PANEL_POSITION: Vector2 = Vector2(140.0, 75.0)
const GAME_OVER_PANEL_SIZE: Vector2 = Vector2(360.0, 210.0)
const GAME_OVER_TITLE: String = "生命耗尽"
const LIFE_FILLED: Color = Color("#ef6b6b")
const PAUSE_SUBTITLE: String = "裂隙工坊 · 隐藏关"
const COMPLETION_SUBTITLE: String = "双面镜碎裂，裂隙核心重新入睡。"
const PAUSE_FOOTER: String = "返回主界面不保存本章进度"
const COMPLETION_FOOTER: String = "本章结算 · 暂停菜单可查看操作"
const PANEL_ANIM_TIME: float = UiReveal.OPEN_DURATION
## Eight-row in-panel reference, keyed to the real route.  This chapter flips
## polarity through crystals/fields, so the shared Q toggle is locked; the
## common SHIFT run and F read/close rows are still listed.
const PAUSE_CONTROLS_HEADER: String = "本关操作"
const PAUSE_CONTROLS_ROWS: Array = [
	["移动", "A / D · ← / →"],
	["奔跑", "{SHIFT}"],
	["跳跃", "{SPACE}"],
	["挥击（异相）", "{J}"],
	["换相", "本章锁定"],
	["阅读 / 关闭", "{F}"],
	["整关重来", "{R}"],
	["暂停菜单", "{ESC}"],
]

var _root: Control
var _header: HudObjective
var _recovery_cover: ColorRect

var _completion_root: Control
var _completion_overlay: ColorRect
var _completion_panel: Panel
var _completion_title: Label
var _completion_subtitle: Label
var _completion_primary: PixelMenuButton
var _completion_replay: PixelMenuButton
var _completion_primary_mainline: bool = false
var _completion_footer: Label
var _completion_reveal: UiReveal

var _game_over_root: ColorRect
var _game_over_panel: Panel
var _game_over_hearts: HitPips
var _game_over_retry: PixelMenuButton
var _game_over_title_button: PixelMenuButton
var _game_over_note: Label
var _game_over_reveal: UiReveal
var _game_over_visible: bool = false

var _pause_root: Control
var _pause_overlay: ColorRect
var _pause_panel: Panel
var _pause_heading: Label
var _pause_subtitle: Label
var _pause_continue: PixelMenuButton
var _pause_restart: PixelMenuButton
var _pause_title: PixelMenuButton
var _pause_quit: PixelMenuButton
var _pause_controls: PixelMenuButton
var _manual_button: PixelMenuButton
var _manual: MechanicManual
var _pause_controls_root: Control
var _pause_controls_back: PixelMenuButton
var _pause_controls_labels: Array[Control] = []
var _pause_footer: Label
var _pause_reveal: UiReveal
var _controls_visible: bool = false
## Pause / game-over 返回标题 share one black-only cover and one disabled-page
## guard, so a double click cannot request two scene changes.
var _title_leave_active: bool = false
var _title_fade: CompletionMirrorFade = null

const HEALTH_PULSE_TIME: float = 1.0

var _health_bar: PlayerHealthBar
var _boss_status: RiftBossStatus
var _q_denied: RiftQDeniedIcon
var _font: Font
var _subtitle: String = ""
var _completion_visible: bool = false
var _pause_visible: bool = false
var _health_target: Node2D = null
var _health_visible: bool = true
var _last_hits: int = 0
var _health_pulse_left: float = 0.0
var _boss_visible: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_font = _load_font()
	_root = Control.new()
	_root.name = "RiftHUDRoot"
	_root.size = VIEW_SIZE
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_header()
	_build_boss_status()
	_build_hit_pips()
	_build_q_denied()
	_build_recovery_cover()
	_build_completion()
	_build_pause()
	_build_manual()
	_build_game_over()

	_completion_reveal = UiReveal.new()
	_completion_reveal.setup(
		self, _completion_root, _completion_overlay, _completion_panel,
		COMPLETION_PANEL_POSITION
	)
	_pause_reveal = UiReveal.new()
	_pause_reveal.setup(
		self, _pause_root, _pause_overlay, _pause_panel, PAUSE_PANEL_POSITION
	)
	_game_over_reveal = UiReveal.new()
	_game_over_reveal.setup(
		self, _game_over_root, _game_over_root, _game_over_panel,
		GAME_OVER_PANEL_POSITION
	)

	set_polarity(false)
	set_objective(DEFAULT_OBJECTIVE)
	show_completion(false, 0.0)
	show_pause(false)
	show_game_over(false)
	_root.modulate.a = 0.0
	var intro_tween: Tween = create_tween()
	intro_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	intro_tween.tween_property(_root, "modulate:a", 1.0, 0.15)


## Pause-page keyboard fallback.  The PixelMenuButton controls already handle
## Enter/Space when the viewport delivers GUI input; while the tree is paused
## this unhandled path keeps every row reachable even if GUI key delivery is
## skipped.  It never runs when the pause page is hidden.
func _unhandled_input(event: InputEvent) -> void:
	if _title_leave_active or not (_pause_visible or _game_over_visible) \
			or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var code: int = int(key_event.physical_keycode)
	if code == 0:
		code = int(key_event.keycode)
	if _game_over_visible:
		_handle_game_over_key(code)
		return
	# The operation reference is a sub-page of the pause panel.  While it is
	# open, Enter/Space only closes that sub-page; it must never resume or
	# restart the chapter behind the table.
	if _controls_visible:
		if code == int(KEY_ESCAPE) or code == int(KEY_F) \
				or code == int(KEY_ENTER) or code == int(KEY_KP_ENTER) \
				or code == int(KEY_SPACE):
			close_controls()
			get_viewport().set_input_as_handled()
			return
		if code == int(KEY_DOWN) or code == int(KEY_TAB) or code == int(KEY_UP):
			if _pause_controls_back != null:
				_pause_controls_back.grab_focus()
			get_viewport().set_input_as_handled()
			return
		return
	if code == int(KEY_F):
		open_controls()
		get_viewport().set_input_as_handled()
		return
	if code == int(KEY_ENTER) or code == int(KEY_KP_ENTER) or code == int(KEY_SPACE):
		var focused: Control = get_viewport().gui_get_focus_owner()
		get_viewport().set_input_as_handled()
		if focused == _pause_restart:
			restart_requested.emit()
		elif focused == _pause_title:
			_request_title()
		elif focused == _pause_quit:
			quit_requested.emit()
		elif focused == _pause_controls:
			open_controls()
		elif focused == _manual_button:
			open_manual()
		else:
			resume_requested.emit()
	elif code == int(KEY_DOWN) or code == int(KEY_TAB):
		_move_pause_focus(1)
		get_viewport().set_input_as_handled()
	elif code == int(KEY_UP):
		_move_pause_focus(-1)
		get_viewport().set_input_as_handled()


## Keyboard fallback for the two-item game-over page.  R is handled by the
## chapter itself, so this only covers focus / activation with Enter, Space
## and the arrow keys.
func _handle_game_over_key(code: int) -> void:
	var chain: Array[PixelMenuButton] = [
		_game_over_retry, _game_over_title_button,
	]
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = chain.find(focused as PixelMenuButton)
	if code == int(KEY_ENTER) or code == int(KEY_KP_ENTER) or code == int(KEY_SPACE):
		get_viewport().set_input_as_handled()
		if index == 1:
			_request_title()
		else:
			restart_requested.emit()
	elif code == int(KEY_DOWN) or code == int(KEY_TAB):
		index = 0 if index < 0 else (index + 1) % chain.size()
		chain[index].grab_focus()
		get_viewport().set_input_as_handled()
	elif code == int(KEY_UP):
		index = chain.size() - 1 if index < 0 else (index - 1 + chain.size()) % chain.size()
		chain[index].grab_focus()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_update_chrome_visibility()
	_update_health_overlay(delta)


## The shared three-cell red bar is fixed at the lower-left HUD corner.  It is
## visible on the route and in the boss fight, hides whenever the tree is paused
## (guide / popup / pause page), during recovery, completion or game over, and
## pulses for a second after an accepted hit.  Only the bar scales.
func _update_health_overlay(delta: float) -> void:
	if _health_bar == null:
		return
	var should_show: bool = (
		_health_visible
		and not get_tree().paused
		and not _completion_visible
		and not _pause_visible
		and not _game_over_visible
		and not (_recovery_cover != null and _recovery_cover.visible)
	)
	if should_show:
		if not _health_bar.visible:
			_health_bar.visible = true
			_health_bar.modulate.a = 0.0
			var tween: Tween = create_tween()
			tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tween.tween_property(_health_bar, "modulate:a", 1.0, 0.15)
	else:
		_health_bar.visible = false
	if not should_show:
		_health_bar.scale = Vector2.ONE
		return
	_health_bar.position = PlayerHealthBar.HUD_POSITION
	_health_pulse_left = maxf(_health_pulse_left - delta, 0.0)
	if _health_pulse_left > 0.0:
		var progress: float = 1.0 - _health_pulse_left / HEALTH_PULSE_TIME
		var wave: float = absf(sin(progress * PI * 3.0)) * (1.0 - progress * 0.35)
		_health_bar.scale = Vector2.ONE * (1.0 + 0.22 * wave)
	else:
		_health_bar.scale = Vector2.ONE


## Pause / guide / mechanic popup / recovery / completion hide the top row and
## boss bar; the health overlay hides itself through _update_health_overlay.
func _update_chrome_visibility() -> void:
	var hidden: bool = (
		_pause_visible
		or _completion_visible
		or _game_over_visible
		or (get_tree() != null and get_tree().paused)
		or (_recovery_cover != null and _recovery_cover.visible)
	)
	if _header != null:
		_header.set_chrome_visible(not hidden)
	if _boss_status != null:
		_boss_status.set_modal_suppressed(hidden)


func _load_font() -> Font:
	return UiFont.get_font()


func _label(
	text_value: String, position_value: Vector2, size_value: Vector2,
	font_size: int, color: Color
) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.position = position_value
	label.size = size_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if _font != null:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.006, 0.014, 0.018, 0.96))
	label.add_theme_constant_override("outline_size", 1)
	return label


func _menu_button(
	text_value: String, position_value: Vector2, size_value: Vector2, variant: int
) -> PixelMenuButton:
	var button: PixelMenuButton = PixelMenuButton.new()
	button.text = text_value
	button.position = position_value
	button.size = size_value
	button.font = _font
	button.font_size = 12
	button.variant = variant
	return button


## Key column for the in-panel control reference.  Same 16x16 inline caps and
## 12 px pixel font as the shared pause page.
func _keys_label(
	text_value: String, position_value: Vector2, size_value: Vector2
) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.scroll_active = false
	label.fit_content = false
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.position = position_value
	label.size = size_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font != null:
		label.add_theme_font_override("normal_font", _font)
	label.add_theme_font_size_override("normal_font_size", 12)
	label.add_theme_color_override("default_color", TEXT)
	label.add_theme_color_override("font_outline_color", Color(0.006, 0.014, 0.018, 0.96))
	label.add_theme_constant_override("outline_size", 1)
	label.text = KeyGlyph.decorate(text_value)
	return label


func _build_header() -> void:
	_header = HudObjective.new()
	_header.name = "HudObjective"
	_root.add_child(_header)
	_header.configure(TITLE, DEFAULT_OBJECTIVE, _font)
	_header.set_polarity(false)


func _build_hit_pips() -> void:
	_health_bar = PlayerHealthBar.new()
	_health_bar.name = "PlayerHealthBar"
	_health_bar.max_segments = 3
	_health_bar.position = PlayerHealthBar.HUD_POSITION
	_health_bar.set_state(3, 3)
	_health_bar.visible = false
	_root.add_child(_health_bar)
	_health_bar.pivot_offset = _health_bar.size * 0.5


func _build_boss_status() -> void:
	_boss_status = RiftBossStatus.new()
	_boss_status.name = "BossStatus"
	_boss_status.position = HudBossBar.HUD_POSITION
	_boss_status.size = HudBossBar.BAR_SIZE
	_boss_status.font = _font
	_root.add_child(_boss_status)
	_boss_status.set_lives(3, 3, true)
	_boss_status.set_active(false)


func _build_q_denied() -> void:
	_q_denied = RiftQDeniedIcon.new()
	_q_denied.name = "QDeniedIcon"
	_root.add_child(_q_denied)


func _build_recovery_cover() -> void:
	_recovery_cover = ColorRect.new()
	_recovery_cover.name = "RecoveryCover"
	_recovery_cover.position = Vector2.ZERO
	_recovery_cover.size = VIEW_SIZE
	_recovery_cover.color = Color(0.0, 0.0, 0.0, 0.0)
	_recovery_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recovery_cover.visible = false
	_root.add_child(_recovery_cover)


func _build_completion() -> void:
	_completion_root = Control.new()
	_completion_root.name = "CompletionRoot"
	_completion_root.position = Vector2.ZERO
	_completion_root.size = VIEW_SIZE
	_completion_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_completion_root.visible = false
	_root.add_child(_completion_root)

	_completion_overlay = ColorRect.new()
	_completion_overlay.name = "CompletionOverlay"
	_completion_overlay.position = Vector2.ZERO
	_completion_overlay.size = VIEW_SIZE
	_completion_overlay.color = Color(0.006, 0.014, 0.018, 0.66)
	_completion_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_completion_root.add_child(_completion_overlay)

	var panel: Panel = Panel.new()
	panel.name = "CompletionPanel"
	panel.position = COMPLETION_PANEL_POSITION
	panel.size = COMPLETION_PANEL_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = GOLD
	style.set_corner_radius_all(0)
	style.anti_aliasing = false
	panel.add_theme_stylebox_override("panel", style)
	_completion_root.add_child(panel)
	_completion_panel = panel
	CompletionEmblem.attach_to(panel)

	_completion_title = _label(
		"裂隙封闭 · 用时 00:00", Vector2(0.0, 12.0), Vector2(400.0, 34.0), 24, GOLD
	)
	_completion_title.name = "CompletionTitle"
	_completion_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_completion_title)

	_completion_subtitle = _label(
		COMPLETION_SUBTITLE, Vector2(0.0, 50.0), Vector2(400.0, 18.0), 12, TEXT
	)
	_completion_subtitle.name = "CompletionSubtitle"
	_completion_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_completion_subtitle)

	var divider: ColorRect = ColorRect.new()
	divider.position = Vector2(70.0, 74.0)
	divider.size = Vector2(260.0, 1.0)
	divider.color = Color(0.45, 0.66, 0.63, 0.5)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(divider)

	_completion_primary = _menu_button(
		"返回主界面", Vector2(110.0, 86.0), Vector2(180.0, 28.0),
		PixelMenuButton.Variant.STONE
	)
	_completion_primary.name = "CompletionPrimary"
	_completion_primary.pressed.connect(_on_completion_primary_pressed)
	panel.add_child(_completion_primary)

	_completion_replay = _menu_button(
		"重玩本关", Vector2(110.0, 126.0), Vector2(180.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_completion_replay.name = "CompletionReplay"
	_completion_replay.pressed.connect(func() -> void: restart_requested.emit())
	panel.add_child(_completion_replay)

	_completion_footer = _label(
		COMPLETION_FOOTER, Vector2(0.0, 158.0), Vector2(400.0, 16.0), 12, DIM
	)
	_completion_footer.name = "CompletionFooter"
	_completion_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_completion_footer)

	_completion_primary.focus_next = _completion_primary.get_path_to(_completion_replay)
	_completion_primary.focus_previous = _completion_primary.get_path_to(_completion_replay)
	_completion_primary.focus_neighbor_bottom = _completion_primary.get_path_to(_completion_replay)
	_completion_primary.focus_neighbor_top = _completion_primary.get_path_to(_completion_replay)
	_completion_replay.focus_next = _completion_replay.get_path_to(_completion_primary)
	_completion_replay.focus_previous = _completion_replay.get_path_to(_completion_primary)
	_completion_replay.focus_neighbor_bottom = _completion_replay.get_path_to(_completion_primary)
	_completion_replay.focus_neighbor_top = _completion_replay.get_path_to(_completion_primary)


func _build_pause() -> void:
	_pause_root = Control.new()
	_pause_root.name = "PauseRoot"
	_pause_root.position = Vector2.ZERO
	_pause_root.size = VIEW_SIZE
	_pause_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.visible = false
	_root.add_child(_pause_root)

	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.position = Vector2.ZERO
	_pause_overlay.size = VIEW_SIZE
	_pause_overlay.color = Color(0.006, 0.014, 0.018, 0.70)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.add_child(_pause_overlay)

	var panel: Panel = Panel.new()
	panel.name = "PausePanel"
	panel.position = PAUSE_PANEL_POSITION
	panel.size = PAUSE_PANEL_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = PANEL_BORDER
	style.set_corner_radius_all(0)
	style.anti_aliasing = false
	panel.add_theme_stylebox_override("panel", style)
	_pause_root.add_child(panel)
	_pause_panel = panel

	_pause_heading = _label(
		"已暂停", Vector2(0.0, 10.0), Vector2(360.0, 28.0), 24, GOLD
	)
	_pause_heading.name = "PauseTitle"
	_pause_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_pause_heading)

	_pause_subtitle = _label(
		PAUSE_SUBTITLE, Vector2(0.0, 38.0), Vector2(360.0, 16.0), 12, MUTED
	)
	_pause_subtitle.name = "PauseSubtitle"
	_pause_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_pause_subtitle)

	_pause_continue = _menu_button(
		"继续游戏", Vector2(76.0, 56.0), Vector2(208.0, 24.0),
		PixelMenuButton.Variant.STONE
	)
	_pause_continue.name = "ContinueButton"
	_pause_continue.pressed.connect(func() -> void: resume_requested.emit())
	panel.add_child(_pause_continue)

	_pause_restart = _menu_button(
		"重新开始本章", Vector2(76.0, 90.0), Vector2(208.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_pause_restart.name = "RestartButton"
	_pause_restart.pressed.connect(func() -> void: restart_requested.emit())
	panel.add_child(_pause_restart)

	_pause_title = _menu_button(
		"返回主界面", Vector2(76.0, 124.0), Vector2(208.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_pause_title.name = "TitleButton"
	_pause_title.pressed.connect(_request_title)
	panel.add_child(_pause_title)

	_pause_quit = _menu_button(
		"退出游戏", Vector2(76.0, 158.0), Vector2(208.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_pause_quit.name = "QuitButton"
	_pause_quit.pressed.connect(func() -> void: quit_requested.emit())
	panel.add_child(_pause_quit)

	# The four existing entries keep their order; 操作 is appended so the real
	# route reference stays one click/F away without adding a settings page.
	_pause_controls = _menu_button(
		"操作", Vector2(76.0, 192.0), Vector2(100.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_pause_controls.name = "ControlsButton"
	_pause_controls.pressed.connect(_on_controls_pressed)
	panel.add_child(_pause_controls)

	_manual_button = _menu_button(
		"手册", Vector2(184.0, 192.0), Vector2(100.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_manual_button.name = "ManualButton"
	_manual_button.pressed.connect(_on_manual_pressed)
	panel.add_child(_manual_button)

	_pause_footer = _label(
		PAUSE_FOOTER, Vector2(0.0, 220.0), Vector2(360.0, 14.0), 12, DIM
	)
	_pause_footer.name = "PauseFooter"
	_pause_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_pause_footer)

	_build_pause_controls(panel)

	var order: Array[PixelMenuButton] = [
		_pause_continue, _pause_restart, _pause_title, _pause_quit,
		_pause_controls, _manual_button,
	]
	for index: int in range(order.size()):
		var current: PixelMenuButton = order[index]
		var next: PixelMenuButton = order[(index + 1) % order.size()]
		var previous: PixelMenuButton = order[(index - 1 + order.size()) % order.size()]
		current.focus_next = current.get_path_to(next)
		current.focus_previous = current.get_path_to(previous)
		current.focus_neighbor_bottom = current.get_path_to(next)
		current.focus_neighbor_top = current.get_path_to(previous)


## One-page 12 px control reference inside the existing 360x236 pause panel.
## It replaces the five buttons and footnote while open; Esc, F or the in-panel
## 返回 button closes it and returns to the unchanged pause menu.
func _build_pause_controls(panel: Panel) -> void:
	_pause_controls_root = Control.new()
	_pause_controls_root.name = "PauseControls"
	_pause_controls_root.position = Vector2(0.0, 56.0)
	_pause_controls_root.size = Vector2(360.0, 180.0)
	_pause_controls_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_controls_root.visible = false
	panel.add_child(_pause_controls_root)

	var header: Label = _label(
		PAUSE_CONTROLS_HEADER, Vector2(0.0, 0.0), Vector2(360.0, 14.0), 12, CYAN
	)
	header.name = "ControlsHeader"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_controls_root.add_child(header)
	_pause_controls_labels.append(header)

	var divider: ColorRect = ColorRect.new()
	divider.position = Vector2(40.0, 16.0)
	divider.size = Vector2(280.0, 1.0)
	divider.color = Color(0.45, 0.66, 0.63, 0.35)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_controls_root.add_child(divider)

	# Eight rows share the 180 px reference sub-page: 15 px steps keep all
	# eight lines plus the hint and 返回 row inside the unchanged 360x236 panel.
	for index: int in range(PAUSE_CONTROLS_ROWS.size()):
		var row: Array = PAUSE_CONTROLS_ROWS[index]
		var row_y: float = 19.0 + float(index) * 15.0
		var keys_label: RichTextLabel = _keys_label(
			String(row[1]), Vector2(54.0, row_y), Vector2(110.0, 14.0)
		)
		_pause_controls_root.add_child(keys_label)
		_pause_controls_labels.append(keys_label)
		var name_label: Label = _label(
			String(row[0]), Vector2(178.0, row_y), Vector2(128.0, 14.0), 12, MUTED
		)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_pause_controls_root.add_child(name_label)
		_pause_controls_labels.append(name_label)

	var hint: Label = _label(
		"Esc / F 返回", Vector2(0.0, 140.0), Vector2(360.0, 13.0), 12, DIM
	)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_controls_root.add_child(hint)
	_pause_controls_labels.append(hint)

	_pause_controls_back = _menu_button(
		"返回", Vector2(76.0, 154.0), Vector2(208.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_pause_controls_back.name = "ControlsBackButton"
	_pause_controls_back.pressed.connect(close_controls)
	_pause_controls_root.add_child(_pause_controls_back)


func _on_controls_pressed() -> void:
	open_controls()


func _build_manual() -> void:
	_manual = MechanicManual.new()
	_manual.name = "MechanicManual"
	_manual.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_manual)


func _on_manual_pressed() -> void:
	open_manual()


func open_manual() -> void:
	if not _pause_visible or _controls_visible or _manual == null:
		return
	_manual.open()


func is_manual_open() -> bool:
	return _manual != null and _manual.is_open()


func get_manual() -> MechanicManual:
	return _manual


func get_manual_button() -> PixelMenuButton:
	return _manual_button


func open_controls() -> void:
	if not _pause_visible or _controls_visible:
		return
	_controls_visible = true
	_set_pause_menu_rows_visible(false)
	_pause_footer.visible = false
	_pause_controls_root.visible = true
	call_deferred("_focus_controls_back")


func close_controls() -> void:
	if not _controls_visible:
		return
	_controls_visible = false
	_pause_controls_root.visible = false
	_set_pause_menu_rows_visible(true)
	_pause_footer.visible = true
	if _pause_visible and _pause_controls != null:
		_pause_controls.grab_focus()


func _set_pause_menu_rows_visible(value: bool) -> void:
	for button: PixelMenuButton in [
		_pause_continue, _pause_restart, _pause_title, _pause_quit,
		_pause_controls, _manual_button,
	]:
		if button != null:
			button.visible = value


func _focus_controls_back() -> void:
	if _controls_visible and _pause_controls_back != null:
		_pause_controls_back.grab_focus()


## Game-over page copied from the approved star-loom page: a dim full-screen
## overlay, 360x210 dark red-edged panel, empty 3-heart row, 重试本章 / 返回标题
## and one dim note.  It is a page, not a pause: the HUD chrome hides behind it.
func _build_game_over() -> void:
	_game_over_root = ColorRect.new()
	_game_over_root.name = "GameOverOverlay"
	_game_over_root.position = Vector2.ZERO
	_game_over_root.size = VIEW_SIZE
	_game_over_root.color = Color(0.006, 0.014, 0.018, 0.76)
	_game_over_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_root.visible = false
	_root.add_child(_game_over_root)

	var panel: Panel = Panel.new()
	panel.name = "GameOverPanel"
	panel.position = GAME_OVER_PANEL_POSITION
	panel.size = GAME_OVER_PANEL_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color("#a8463f")
	style.set_corner_radius_all(0)
	style.anti_aliasing = false
	panel.add_theme_stylebox_override("panel", style)
	_game_over_root.add_child(panel)
	_game_over_panel = panel

	var title: Label = _label(
		GAME_OVER_TITLE, Vector2(0.0, 12.0), Vector2(360.0, 34.0), 24, GOLD
	)
	title.name = "GameOverTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(title)

	_game_over_hearts = HitPips.new()
	_game_over_hearts.name = "GameOverHearts"
	_game_over_hearts.kind = HitPips.Kind.HEART
	_game_over_hearts.max_pips = 3
	_game_over_hearts.pip_size = 12.0
	_game_over_hearts.gap = 6.0
	_game_over_hearts.filled_color = LIFE_FILLED
	_game_over_hearts.empty_color = Color(0.58, 0.32, 0.34, 0.95)
	_game_over_hearts.position = Vector2(132.0, 52.0)
	_game_over_hearts.scale = Vector2(2.0, 2.0)
	panel.add_child(_game_over_hearts)
	_game_over_hearts.set_state(0, 3)

	_game_over_retry = _menu_button(
		"重试本章", Vector2(76.0, 84.0), Vector2(208.0, 28.0),
		PixelMenuButton.Variant.STONE
	)
	_game_over_retry.name = "GameOverRetryButton"
	_game_over_retry.pressed.connect(func() -> void: restart_requested.emit())
	panel.add_child(_game_over_retry)

	_game_over_title_button = _menu_button(
		"返回标题", Vector2(76.0, 120.0), Vector2(208.0, 24.0),
		PixelMenuButton.Variant.OPTION
	)
	_game_over_title_button.name = "GameOverTitleButton"
	_game_over_title_button.pressed.connect(_request_title)
	panel.add_child(_game_over_title_button)

	_game_over_note = _label(
		"R 重试本章 · 生命重置为 3", Vector2(0.0, 164.0), Vector2(360.0, 16.0), 12, DIM
	)
	_game_over_note.name = "GameOverNote"
	_game_over_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_game_over_note)

	_game_over_retry.focus_next = _game_over_retry.get_path_to(_game_over_title_button)
	_game_over_retry.focus_previous = _game_over_retry.get_path_to(_game_over_title_button)
	_game_over_retry.focus_neighbor_bottom = _game_over_retry.get_path_to(_game_over_title_button)
	_game_over_retry.focus_neighbor_top = _game_over_retry.get_path_to(_game_over_title_button)
	_game_over_title_button.focus_next = _game_over_title_button.get_path_to(_game_over_retry)
	_game_over_title_button.focus_previous = _game_over_title_button.get_path_to(_game_over_retry)
	_game_over_title_button.focus_neighbor_bottom = _game_over_title_button.get_path_to(_game_over_retry)
	_game_over_title_button.focus_neighbor_top = _game_over_title_button.get_path_to(_game_over_retry)


# --- public state ----------------------------------------------------------

func set_polarity(positive: bool) -> void:
	if _header != null:
		_header.set_polarity(positive)


func set_boss_visible(value: bool) -> void:
	_boss_visible = value
	if _boss_status != null:
		_boss_status.set_active(value)


func is_boss_visible() -> bool:
	return _boss_visible and _boss_status != null and _boss_status.is_bar_visible()


func set_boss_state(
	phase_index: int, phase_count: int, core_hp: int, max_core: int,
	gold_intact: bool, cyan_intact: bool, exposed: bool
) -> void:
	if _boss_status == null:
		return
	_boss_status.set_state(
		phase_index, phase_count, core_hp, max_core,
		gold_intact, cyan_intact, exposed
	)


func set_anchor_state(
	gold_anchored: bool, cyan_anchored: bool,
	gold_window: float, cyan_window: float
) -> void:
	if _boss_status == null:
		return
	_boss_status.set_anchor_state(
		gold_anchored, cyan_anchored, gold_window, cyan_window
	)


## The run's three life hearts sit under the boss bar, not mixed into the
## lower-left health value.
func set_lives(current: int, total: int) -> void:
	if _boss_status == null:
		return
	_boss_status.set_lives(current, total, true)


func get_lives() -> int:
	if _boss_status == null:
		return 0
	return _boss_status.get_lives_current()


func get_max_lives() -> int:
	if _boss_status == null:
		return 0
	return _boss_status.get_lives_max()


func is_lives_visible() -> bool:
	return _boss_status != null and _boss_status.is_lives_visible()


func get_boss_status() -> RiftBossStatus:
	return _boss_status


func flash_q_denied(target: Node2D) -> void:
	if _q_denied == null:
		return
	_q_denied.flash(target)


func is_q_denied_visible() -> bool:
	return _q_denied != null and _q_denied.is_showing()


func get_q_denied_count() -> int:
	return _q_denied.get_flash_count() if _q_denied != null else 0


func get_q_denied_rect() -> Rect2:
	return _q_denied.get_icon_rect() if _q_denied != null else Rect2()


## The permanent "金/青 相性 …" legend row was removed in the 2026-11-26
## rework.  The boss status row carries the only persistent icon state.
func has_element_legend() -> bool:
	return false


## hits_taken = 0 keeps all three segments filled; 1 removes one; 3 empties
## the bar.  A new hit starts the one-second bar pulse.
func set_player_hits(hits_taken: int, max_hits: int = 3) -> void:
	if _health_bar == null:
		return
	if hits_taken > _last_hits:
		_health_pulse_left = HEALTH_PULSE_TIME
	_last_hits = hits_taken
	_health_bar.set_state(max_hits - hits_taken, max_hits)
	_health_bar.pivot_offset = _health_bar.size * 0.5


## Kept for the existing chapter call.  The bar is fixed at the lower-left, so
## the player's screen position no longer affects it.
func set_health_target(player: Node2D) -> void:
	_health_target = player


func set_player_health_visible(value: bool) -> void:
	_health_visible = value
	if not value:
		if _health_bar != null:
			_health_bar.visible = false
			_health_bar.scale = Vector2.ONE


func is_player_health_visible() -> bool:
	return _health_bar != null and _health_bar.visible


func get_player_health_rect() -> Rect2:
	if _health_bar == null:
		return Rect2()
	return Rect2(_health_bar.position, _health_bar.size)


func get_health_pulse_left() -> float:
	return _health_pulse_left


func get_phase_icon() -> PolarityPhaseIcon:
	return _header.get_phase_icon() if _header != null else null


func get_phase_icon_kind() -> String:
	return _header.get_phase_kind() if _header != null else ""


func is_affinity_text_visible() -> bool:
	return false


func set_objective(text_value: String) -> void:
	_subtitle = text_value
	if _header != null:
		_header.set_objective(text_value)


func show_event(text_value: String, seconds: float = 1.5) -> void:
	if _header != null:
		_header.show_event(text_value, seconds)


func hide_event() -> void:
	if _header != null:
		_header.clear_event()


func set_recovery_alpha(value: float) -> void:
	if _recovery_cover == null:
		return
	var alpha: float = clampf(value, 0.0, 1.0)
	_recovery_cover.visible = alpha > 0.0
	_recovery_cover.color = Color(0.0, 0.0, 0.0, alpha)
	_update_chrome_visibility()


func show_completion(value: bool, elapsed_seconds: float = 0.0) -> void:
	var changed: bool = value != _completion_visible
	_completion_visible = value
	if _header != null:
		_header.clear_event()
	if _completion_title != null:
		_completion_title.text = "裂隙封闭 · 用时 %s" % _format_time(elapsed_seconds)
	if _completion_root == null:
		return
	if value:
		if changed:
			_completion_reveal.play_open()
		_update_chrome_visibility()
		_update_health_overlay(0.0)
		call_deferred("_focus_completion")
		return
	if changed:
		_completion_reveal.snap_closed()
	_release_completion_focus()
	_update_chrome_visibility()
	_update_health_overlay(0.0)


func show_pause(value: bool) -> void:
	var changed: bool = value != _pause_visible
	_pause_visible = value
	if not value and _manual != null and _manual.is_open():
		_manual.close()
	if _pause_root == null:
		return
	if value:
		# Every fresh pause opens on the unchanged four-item menu, never on a
		# table left over from the previous pause.
		_set_controls_open_immediate(false)
		if changed:
			_pause_reveal.play_open()
		_update_chrome_visibility()
		_update_health_overlay(0.0)
		call_deferred("_focus_pause")
		return
	_set_controls_open_immediate(false)
	if changed:
		_pause_reveal.play_close()
	_release_pause_focus()
	_update_chrome_visibility()
	_update_health_overlay(0.0)
	if _completion_visible:
		call_deferred("_focus_completion")


func show_game_over(value: bool, lives: int = 0) -> void:
	var was_visible: bool = _game_over_visible
	_game_over_visible = value
	if _game_over_root == null:
		return
	if _game_over_hearts != null:
		_game_over_hearts.set_state(lives, 3)
	if value:
		if _game_over_reveal != null:
			_game_over_reveal.play_open()
		else:
			_game_over_root.visible = true
		_update_chrome_visibility()
		_update_health_overlay(0.0)
		call_deferred("_focus_game_over")
		return
	if _game_over_reveal != null:
		if was_visible:
			_game_over_reveal.play_close()
		else:
			_game_over_reveal.snap_closed()
	else:
		_game_over_root.visible = false
	_release_game_over_focus()
	_update_chrome_visibility()
	_update_health_overlay(0.0)


func _set_controls_open_immediate(value: bool) -> void:
	_controls_visible = value
	if _pause_controls_root != null:
		_pause_controls_root.visible = value
	_set_pause_menu_rows_visible(not value)
	if _pause_footer != null:
		_pause_footer.visible = not value


func _move_pause_focus(step: int) -> void:
	var order: Array[PixelMenuButton] = [
		_pause_continue, _pause_restart, _pause_title, _pause_quit,
		_pause_controls, _manual_button,
	]
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = order.find(focused as PixelMenuButton)
	if index < 0:
		index = 0
	var next_index: int = (index + step + order.size()) % order.size()
	order[next_index].grab_focus()


func _focus_pause() -> void:
	if _pause_visible and _pause_continue != null:
		_pause_continue.grab_focus()


func _release_pause_focus() -> void:
	for button: PixelMenuButton in [
		_pause_continue, _pause_restart, _pause_title, _pause_quit,
		_pause_controls, _pause_controls_back,
	]:
		if button != null:
			button.release_focus()


func _focus_completion() -> void:
	if _completion_visible and _completion_primary != null:
		_completion_primary.grab_focus()


func _focus_game_over() -> void:
	if _game_over_visible and _game_over_retry != null:
		_game_over_retry.grab_focus()


func _release_game_over_focus() -> void:
	for button: PixelMenuButton in [_game_over_retry, _game_over_title_button]:
		if button != null:
			button.release_focus()


## Shared pause / game-over exit: stay on the page until the black-only cover
## reaches alpha 1, then hand the real title change to the chapter.
func _request_title() -> void:
	if _title_leave_active:
		return
	_title_leave_active = true
	_set_all_buttons_disabled(true)
	if not CompletionMirrorFade.play_black(self, _emit_title_after_black):
		_emit_title_after_black()
		return
	_title_fade = get_node_or_null("CompletionMirrorFade") as CompletionMirrorFade


func _emit_title_after_black() -> void:
	title_requested.emit()


func _set_all_buttons_disabled(value: bool) -> void:
	for button: PixelMenuButton in [
		_pause_continue, _pause_restart, _pause_title, _pause_quit,
		_pause_controls, _manual_button, _pause_controls_back,
		_game_over_retry, _game_over_title_button,
	]:
		if button != null:
			button.disabled = value


func _release_completion_focus() -> void:
	for button: PixelMenuButton in [_completion_primary, _completion_replay]:
		if button != null:
			button.release_focus()


func _format_time(seconds: float) -> String:
	var total: int = maxi(int(floor(seconds)), 0)
	return "%02d:%02d" % [total / 60, total % 60]


# --- test / capture accessors ---------------------------------------------

func get_header() -> HudObjective:
	return _header


func get_title_text() -> String:
	return _header.get_title_text() if _header != null else TITLE


func get_objective_text() -> String:
	return _subtitle


func get_affinity_text() -> String:
	return _header.get_affinity_text() if _header != null else ""


func is_completion_visible() -> bool:
	return _completion_visible


func get_completion_text() -> String:
	return _completion_title.text if _completion_title != null else ""


func get_completion_subtitle_text() -> String:
	return _completion_subtitle.text if _completion_subtitle != null else ""


func get_completion_footer_text() -> String:
	return _completion_footer.text if _completion_footer != null else ""


func get_completion_primary_button() -> PixelMenuButton:
	return _completion_primary


func get_completion_replay_button() -> PixelMenuButton:
	return _completion_replay


## Completion-page-only label/action swap used by a hidden side run.  The pause
## page and game-over page keep their own 返回主界面 rows.
func set_completion_primary_action(text_value: String, continue_mainline: bool) -> void:
	_completion_primary_mainline = continue_mainline
	if _completion_primary != null:
		_completion_primary.text = text_value


func is_completion_primary_mainline() -> bool:
	return _completion_primary_mainline


func _on_completion_primary_pressed() -> void:
	if _completion_primary != null:
		_completion_primary.disabled = true
	# The hidden side run leaves through an in-world double mirror: the chapter
	# owns that walk/fade beat so the player sees the glass at their feet.  The
	# generic emblem fade would cut it off before the mirror can appear.
	if _completion_primary_mainline:
		mainline_requested.emit()
		return
	if not CompletionMirrorFade.play(self, _emit_completion_primary):
		_emit_completion_primary()


## 0.5 s mirror ripple + black, then the real title/mainline hand-off.
func _emit_completion_primary() -> void:
	if _completion_primary_mainline:
		mainline_requested.emit()
		return
	title_requested.emit()


func get_completion_mirror_fade() -> CompletionMirrorFade:
	return get_node_or_null("CompletionMirrorFade") as CompletionMirrorFade


func get_completion_panel_rect() -> Rect2:
	return Rect2(COMPLETION_PANEL_POSITION, COMPLETION_PANEL_SIZE)


func is_game_over_visible() -> bool:
	return _game_over_visible


func get_game_over_panel_rect() -> Rect2:
	return Rect2(GAME_OVER_PANEL_POSITION, GAME_OVER_PANEL_SIZE)


func get_game_over_hearts() -> HitPips:
	return _game_over_hearts


func get_game_over_retry_button() -> PixelMenuButton:
	return _game_over_retry


func get_game_over_title_button() -> PixelMenuButton:
	return _game_over_title_button


func get_game_over_title_text() -> String:
	return GAME_OVER_TITLE


func get_game_over_note_text() -> String:
	return _game_over_note.text if _game_over_note != null else ""


func get_game_over_panel_alpha() -> float:
	return _game_over_reveal.get_shade_alpha() if _game_over_reveal != null else 0.0


func is_game_over_button_focused() -> bool:
	if not _game_over_visible:
		return false
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused == _game_over_retry or focused == _game_over_title_button


func is_pause_visible() -> bool:
	return _pause_visible


func get_pause_title_text() -> String:
	return _pause_heading.text if _pause_heading != null else ""


func get_pause_subtitle_text() -> String:
	return _pause_subtitle.text if _pause_subtitle != null else ""


func get_pause_footer_text() -> String:
	return _pause_footer.text if _pause_footer != null else ""


func get_continue_button() -> PixelMenuButton:
	return _pause_continue


func get_restart_button() -> PixelMenuButton:
	return _pause_restart


func get_title_button() -> PixelMenuButton:
	return _pause_title


func get_title_fade() -> CompletionMirrorFade:
	return _title_fade


func get_quit_button() -> PixelMenuButton:
	return _pause_quit


func get_pause_controls_button() -> PixelMenuButton:
	return _pause_controls


func get_pause_controls_back_button() -> PixelMenuButton:
	return _pause_controls_back


func is_controls_visible() -> bool:
	return _controls_visible


func has_controls_section() -> bool:
	return _pause_controls_root != null


func get_controls_text() -> String:
	var lines: Array[String] = []
	for row: Array in PAUSE_CONTROLS_ROWS:
		lines.append("%s  %s" % [
			KeyGlyph.plain(String(row[1])),
			String(row[0]),
		])
	return "\n".join(lines)


func get_control_label_font_sizes() -> Array[int]:
	var sizes: Array[int] = []
	for control: Control in _pause_controls_labels:
		if control == null:
			continue
		if control is RichTextLabel:
			sizes.append(
				(control as RichTextLabel).get_theme_font_size("normal_font_size")
			)
		else:
			sizes.append(control.get_theme_font_size("font_size"))
	return sizes


func get_pause_panel_rect() -> Rect2:
	return Rect2(PAUSE_PANEL_POSITION, PAUSE_PANEL_SIZE)


func get_recovery_cover() -> ColorRect:
	return _recovery_cover


func get_completion_title_label() -> Label:
	return _completion_title


## Current event text, whether or not its fade-out has finished.
func get_event_text() -> String:
	return _header.get_event_text() if _header != null else ""


func is_event_visible() -> bool:
	return _header != null and _header.is_event_visible()


## Compatibility name kept from the old heart row; the value is now the shared
## red health VALUE bar.
func get_hit_pips() -> PlayerHealthBar:
	return _health_bar


func get_hit_pips_rect() -> Rect2:
	if _health_bar == null:
		return Rect2()
	return Rect2(_health_bar.position, _health_bar.size)


func get_player_health_bar() -> PlayerHealthBar:
	return _health_bar


func get_health_label() -> Label:
	return null


func is_health_bar_visible() -> bool:
	return _health_bar != null and _health_bar.visible


func get_pause_panel_alpha() -> float:
	return _pause_reveal.get_shade_alpha() if _pause_reveal != null else 0.0


func get_pause_panel_offset() -> float:
	return _pause_reveal.get_panel_offset_y() if _pause_reveal != null else 0.0


func get_completion_panel_alpha() -> float:
	return _completion_reveal.get_shade_alpha() if _completion_reveal != null else 0.0


func get_completion_panel_offset() -> float:
	return (
		_completion_reveal.get_panel_offset_y() if _completion_reveal != null else 0.0
	)


func is_panel_animating() -> bool:
	var pause_animating: bool = _pause_reveal != null and _pause_reveal.is_animating()
	var completion_animating: bool = (
		_completion_reveal != null and _completion_reveal.is_animating()
	)
	return pause_animating or completion_animating


func get_panel_anim_time() -> float:
	return PANEL_ANIM_TIME


## The opening film hands the screen back to live gameplay.  Show the real HUD
## node and fade its chrome in from transparent; the film's own CanvasLayer UI
## is already gone.  Pause-process keeps the fade honest if a modal opens.
func fade_in_after_intro(seconds: float = 0.35) -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_root, "modulate:a", 1.0, maxf(seconds, 0.01))


func set_chrome_alpha(value: float) -> void:
	if _root != null:
		_root.modulate.a = clampf(value, 0.0, 1.0)


func get_chrome_alpha() -> float:
	return _root.modulate.a if _root != null else 0.0
