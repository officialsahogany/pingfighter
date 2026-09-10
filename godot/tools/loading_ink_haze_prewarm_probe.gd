extends SceneTree

const BattleLoadingScreenRenderer := preload("res://scripts/core/battle_loading_screen_renderer.gd")
const LoadingCameoHost := preload("res://scripts/core/loading_cameo_host.gd")
const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := str(args[0]) if not args.is_empty() else "renderer_step0"
	var started_usec := Time.get_ticks_usec()
	var poll_count := 0
	var max_poll_usec := 0
	match mode:
		"boot_l1":
			LoadingInkHazeHost.prewarm_assets(true)
		"haze_full":
			LoadingInkHazeHost.prewarm_assets(false)
		"cameo":
			LoadingCameoHost.prewarm_assets()
		"renderer_step0":
			var sync_renderer := BattleLoadingScreenRenderer.new()
			sync_renderer.prewarm_assets()
		"renderer_threaded":
			var threaded_renderer := BattleLoadingScreenRenderer.new()
			var finished := false
			while not finished and poll_count < 600:
				var poll_started_usec := Time.get_ticks_usec()
				finished = threaded_renderer.prewarm_assets_step()
				max_poll_usec = maxi(max_poll_usec, Time.get_ticks_usec() - poll_started_usec)
				poll_count += 1
				if not finished:
					await process_frame
			if not finished:
				push_error("threaded renderer prewarm exceeded 600 rendered polls")
				quit(3)
				return
		_:
			push_error("unknown prewarm probe mode: %s" % mode)
			quit(2)
			return
	var elapsed_usec := Time.get_ticks_usec() - started_usec
	print("loading_ink_haze_prewarm_probe mode=%s elapsed_usec=%d poll_count=%d max_poll_usec=%d" % [
		mode,
		elapsed_usec,
		poll_count,
		max_poll_usec,
	])
	quit(0)
