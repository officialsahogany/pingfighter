extends RefCounted

const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)


func begin_stage_landing_intro(
	flow: Object,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	cached_module_getter: Callable
) -> void:
	if flow == null:
		return
	if bool(flow.get("_stage_landing_intro_started")) or not bool(flow.get("_battle_initialized")):
		return
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var sample_start := _perf_begin(perf_logger)
	var logo_intro: Object = _get_module(cached_module_getter, "penguin_logo_intro")
	_perf_end(perf_logger, "process.intro.begin_stage_landing.logo_gate", sample_start)
	if logo_intro != null and logo_intro.has_method("is_audio_playing") and bool(logo_intro.is_audio_playing()):
		_queue_redraw(owner)
		return
	if TowerAscentFeatureFlags.is_vertical_slice_enabled():
		sample_start = _perf_begin(perf_logger)
		var start_card: Object = _get_module(module_getter, "tower_start_card_state")
		var start_card_active := false
		if (
			start_card != null
			and start_card.has_method("begin")
		):
			start_card_active = bool(start_card.begin(owner, registry))
		_perf_end(perf_logger, "process.intro.begin_stage_landing.tower_start_card", sample_start)
		if start_card_active:
			_queue_redraw(owner)
			return
	# 한미량 Stage 1 서막은 부트 로딩이 끝난 뒤, 랜딩/공 소환 인트로보다
	# 먼저 재생한다. character-select transient request가 있는 한미량 Stage 1
	# 진입만 재생하며, 감상 이력은 재생 차단이 아니라 스킵 락 분기에만 쓴다.
	sample_start = _perf_begin(perf_logger)
	var han_miryang_prologue: Object = _get_module(module_getter, "stage1_han_miryang_prologue_presentation")
	var han_miryang_started := false
	if (
		han_miryang_prologue != null
		and han_miryang_prologue.has_method("begin")
	):
		han_miryang_started = bool(han_miryang_prologue.begin(owner, registry))
	_perf_end(perf_logger, "process.intro.begin_stage_landing.han_miryang_prologue", sample_start)
	if han_miryang_started:
		# Stage 1 제례 BGM을 서막에서 시작해 랜딩/전투까지 끊김 없이 잇는다.
		start_battle_bgm(flow, owner, module_getter)
		_queue_redraw(owner)
		return
	# 스테이지 7 프리배틀 영상 게이트: 랜딩 BGM 시작 전에 아카무 인트로
	# 시네마틱을 먼저 재생한다. begin_video가 true면(영상 무장 성공) 랜딩을
	# 시작하지 않고 반환 — 인트로 프레임 컨트롤러가 영상을 구동하고, 완료 후
	# 같은 엔트리의 begin_video는 false를 반환해 정상 랜딩으로 진행된다.
	sample_start = _perf_begin(perf_logger)
	var stage7_akamu_prebattle_presentation: Object = _get_module(module_getter, "stage7_akamu_prebattle_presentation")
	var stage7_video_started := false
	if (
		stage7_akamu_prebattle_presentation != null
		and stage7_akamu_prebattle_presentation.has_method("begin_video")
	):
		stage7_video_started = bool(stage7_akamu_prebattle_presentation.begin_video(owner, registry))
	_perf_end(perf_logger, "process.intro.begin_stage_landing.stage7_prebattle", sample_start)
	if stage7_video_started:
		_queue_redraw(owner)
		return
	sample_start = _perf_begin(perf_logger)
	start_battle_bgm(flow, owner, module_getter)
	_perf_end(perf_logger, "process.intro.begin_stage_landing.battle_bgm", sample_start)
	flow.set("_stage_landing_intro_started", true)
	sample_start = _perf_begin(perf_logger)
	var landing_intro: Object = _get_module(module_getter, "stage_landing_intro")
	var landing_started := false
	if landing_intro != null and landing_intro.has_method("begin"):
		landing_started = bool(landing_intro.begin(owner, registry))
	_perf_end(perf_logger, "process.intro.begin_stage_landing.landing_intro", sample_start)
	if landing_started:
		_queue_redraw(owner)
		return
	if flow.has_method("begin_ball_spawn_intro"):
		sample_start = _perf_begin(perf_logger)
		flow.begin_ball_spawn_intro(owner, registry, module_getter)
		_perf_end(perf_logger, "process.intro.begin_stage_landing.ball_spawn_fallback", sample_start)


func begin_ball_spawn_intro(flow: Object, owner: Object, registry: Object, module_getter: Callable) -> void:
	if flow == null:
		return
	if bool(flow.get("_ball_spawn_intro_started")) or not bool(flow.get("_battle_initialized")):
		return
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	flow.set("_ball_spawn_intro_started", true)
	var sample_start := _perf_begin(perf_logger)
	_stage_acquisition_cinematic(owner, registry, module_getter)
	_perf_end(perf_logger, "process.intro.begin_ball_spawn.acquisition_cinematic", sample_start)
	sample_start = _perf_begin(perf_logger)
	var ball_spawn_intro: Object = _get_module(module_getter, "stage_ball_spawn_intro")
	var ball_spawn_started := false
	if ball_spawn_intro != null and ball_spawn_intro.has_method("begin"):
		ball_spawn_started = bool(ball_spawn_intro.begin(owner, registry))
	_perf_end(perf_logger, "process.intro.begin_ball_spawn.stage_ball_spawn_intro", sample_start)
	if ball_spawn_started:
		_queue_redraw(owner)


# Policy (b), 2026-06-11: the mythic/legendary acquisition cinematic host
# (~11 nodes, 3 GPUParticles2D) and the mythic icon sheets are staged at
# ball-spawn-intro start — entry and stage transition both pass here, with
# the owner available and outside rally frames — so the first mid-battle
# pickup no longer pays the ~52ms ensure_host cold start. The boot
# stage-runtime prewarm stays asset-only per its smoke contract
# (battle_boot_resource_prewarm_smoke). Idempotent: the runtime prewarm
# no-ops once the host exists and the loader cache holds the sheet paths.
func _stage_acquisition_cinematic(owner: Object, registry: Object, module_getter: Callable) -> void:
	var mythic_item_runtime: Object = _get_module(module_getter, "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("prewarm_acquisition_cinematic"):
		mythic_item_runtime.prewarm_acquisition_cinematic(owner, registry)


func start_battle_bgm(flow: Object, owner: Object, module_getter: Callable) -> void:
	if flow == null or bool(flow.get("_battle_bgm_started")):
		return
	flow.set("_battle_bgm_started", true)
	var audio: Object = _get_module(module_getter, "game_audio")
	if audio != null and audio.has_method("play_stage_bgm"):
		audio.play_stage_bgm(int(owner.get("current_stage")))


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _queue_redraw(owner: Object) -> void:
	if owner != null and owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
