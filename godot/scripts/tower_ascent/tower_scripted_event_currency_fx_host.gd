extends Node2D

# Thin Tower consumer: animation, particles, materials and aura geometry remain
# owned by the existing Plaza modules. This host only schedules a finite burst.
const PlazaCoinTradeFxRuntimeHost := preload("res://scripts/plaza/plaza_coin_trade_fx_runtime_host.gd")
const PlazaCoinTradeAuraRenderer := preload("res://scripts/plaza/plaza_coin_trade_aura_renderer.gd")
const ItemRewardFeedbackAudio := preload("res://scripts/audio/item_reward_feedback_audio.gd")
const BASE_VIEW_SIZE := Vector2(760.0, 750.0)
const COIN_RECT := Rect2(350.0, 400.0, 60.0, 44.0)
const BURST_DURATION := 0.65

var _shared: PlazaCoinTradeFxRuntimeHost
var _audio: AudioStreamPlayer
var _additive: Material
var _aura: ShaderMaterial
var _burst: ShaderMaterial
var _snapshot: Dictionary = {}
var _elapsed := 0.0
var _playing := false
var _prepared := false
var _prepare_count := 0
var _play_count := 0
var _audio_play_count := 0
var _kind := ""


func _ready() -> void:
	set_process(false)
	visible = false


func prepare() -> void:
	if _prepared:
		return
	_prepare_count += 1
	_shared = PlazaCoinTradeFxRuntimeHost.new()
	_shared.name = "SharedPlazaCoinFx"
	add_child(_shared)
	_shared.ensure_ready()
	_additive = _shared.get_additive_material()
	_aura = _shared.get_aura_material()
	_burst = _shared.get_burst_material()
	_shared.tear_down()
	_audio = AudioStreamPlayer.new()
	_audio.name = "ScriptedEventTradeSfx"
	_audio.bus = "SFX"
	_audio.volume_db = ItemRewardFeedbackAudio.TRADE_SOUND_GAIN_DB
	add_child(_audio)
	# One lookup at Tower entry. An absent resource remains unavailable; the
	# action and drawing paths never retry it or materialize imports.
	if ResourceLoader.exists(ItemRewardFeedbackAudio.TRADE_SOUND_PATH):
		var stream := load(ItemRewardFeedbackAudio.TRADE_SOUND_PATH) as AudioStreamWAV
		if stream != null and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			_audio.stream = stream
	_prepared = true


func play_change(kind: String) -> bool:
	if not _prepared or not is_inside_tree() or kind not in ["spend", "gain"]:
		return false
	stop()
	_kind = kind
	_play_count += 1
	_elapsed = 0.0
	_playing = true
	visible = true
	_shared.visible = true
	_shared.play_burst()
	_update_frame()
	if _audio.stream != null:
		_audio.play()
		_audio_play_count += 1
	set_process(true)
	return true


func stop() -> void:
	_playing = false
	_snapshot.clear()
	visible = false
	set_process(false)
	if is_instance_valid(_shared):
		_shared.tear_down()
		_shared.visible = false
	if is_instance_valid(_audio):
		_audio.stop()
	queue_redraw()


func release() -> void:
	stop()
	# stop() keeps the warmed children reusable. Release also retires detached
	# children and their resource references, even when this host survives exit.
	if is_instance_valid(_audio):
		_audio.stream = null
		remove_child(_audio)
		_audio.queue_free()
	_audio = null
	if is_instance_valid(_shared):
		remove_child(_shared)
		_shared.queue_free()
	_shared = null
	_additive = null
	_aura = null
	_burst = null
	_prepared = false


func _exit_tree() -> void:
	release()


func _process(delta: float) -> void:
	_elapsed += maxf(0.0, delta)
	if _elapsed >= BURST_DURATION:
		stop()
		return
	_update_frame()


func _update_frame() -> void:
	var view_size := get_viewport_rect().size
	var view_scale := minf(view_size.x / BASE_VIEW_SIZE.x, view_size.y / BASE_VIEW_SIZE.y)
	scale = Vector2.ONE * view_scale
	position = (view_size - BASE_VIEW_SIZE * view_scale) * 0.5
	_snapshot = _shared.build_aura_snapshot(COIN_RECT, 1.0, 0.0, 0.0)
	_shared.sync_particles("shop", false, {"rect": COIN_RECT}, 0.0, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if _playing:
		PlazaCoinTradeAuraRenderer.draw(self, _snapshot, _elapsed, _additive, _aura, _burst)


func get_status() -> Dictionary:
	return {
		"prepared": _prepared,
		"prepare_count": _prepare_count,
		"play_count": _play_count,
		"audio_play_count": _audio_play_count,
		"audio_ready": is_instance_valid(_audio) and _audio.stream != null,
		"audio_playing": is_instance_valid(_audio) and _audio.playing,
		"playing": _playing,
		"kind": _kind,
		"shared": _shared.get_status() if is_instance_valid(_shared) else {},
	}
