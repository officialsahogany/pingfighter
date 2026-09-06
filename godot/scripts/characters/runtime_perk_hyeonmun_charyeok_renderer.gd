extends RefCounted

const SustainedGauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ICON_TEXTURE: Texture2D = preload("res://assets/sprites/perks/sage_ring_mugong_icon.png")

const TIMER_STACK_KEY := "hyeonmun_charyeok"
const TIMER_BAR_SIZE := SustainedGauge.Stack.TIMER_BAR_SIZE
const TIMER_BAR_MARGIN := SustainedGauge.Stack.TIMER_BAR_MARGIN
const TIMER_STACK_SPACING := SustainedGauge.Stack.TIMER_STACK_SPACING


func draw(canvas: CanvasItem, timer_stack: Object, snapshot: Dictionary) -> void:
	if canvas == null or not bool(snapshot.get("active", false)):
		return
	var row := claim_timer_stack_index(timer_stack)
	var label := "%s +%d  %s" % [
		LanguageSettings.localize_perk_name("sage_ring", "현문차력"),
		maxi(0, int(snapshot.get("level_bonus", 0))),
		_format_seconds(maxf(0.0, float(snapshot.get("remaining_sec", 0.0))))]
	SustainedGauge.draw(canvas, row, float(snapshot.get("duration_ratio", 0.0)), ICON_TEXTURE, label,
		&"violet", SustainedGauge.is_reduced_lod(), &"hyeonmun_charyeok")


func get_timer_bar_position(stack_index: int) -> Vector2:
	return SustainedGauge.get_timer_bar_position(stack_index)


func claim_timer_stack_index(timer_stack: Object) -> int:
	return SustainedGauge.claim_stack_index(timer_stack, TIMER_STACK_KEY)


func _format_seconds(seconds: float) -> String:
	var language := LanguageSettings.get_language()
	if language == LanguageSettings.LANGUAGE_CHINESE or language == LanguageSettings.LANGUAGE_JAPANESE:
		return "%.1f秒" % seconds
	if language == LanguageSettings.LANGUAGE_RUSSIAN:
		return "%.1fс" % seconds
	if language in [
		LanguageSettings.LANGUAGE_ENGLISH,
		LanguageSettings.LANGUAGE_SPANISH,
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL,
	]:
		return "%.1fs" % seconds
	return "%.1f초" % seconds
