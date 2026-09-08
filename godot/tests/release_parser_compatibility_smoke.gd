extends SceneTree

const Seal := preload("res://tests/support/release_parser_seal.gd")


func _init() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(Seal.PATTERN_PATH))
	if not manifest is Dictionary or manifest.get("schema_version") != 1 or not manifest.get("patterns") is Array or manifest["patterns"].is_empty():
		printerr("release_parser_compatibility_smoke: invalid/empty pattern manifest")
		quit(1)
		return
	var patterns: Array = manifest["patterns"]
	var failures: Array[String] = []
	var allowed := "queue_free()\nobj.free()\nobj . free ()\nself.free()\ncall(\"free\")\ncall_deferred(\"free\")\n# free()\nvar text = \"\"\"\nfree()\n\"\"\"\n"
	if not Seal.scan_source(allowed, "allowed.gd", patterns).is_empty():
		failures.append("qualified/queued/dynamic calls, comments and strings must remain allowed")
	var reverse := "extends Node\nfunc tear_down():\n\tfree() # injected regression\n"
	var reverse_findings := Seal.scan_source(reverse, "reverse.gd", patterns)
	if reverse_findings.size() != 1 or not reverse_findings[0].begins_with("reverse.gd:3 "):
		failures.append("reverse fixture must detect exactly one bare call at reverse.gd:3")
	else:
		print("release_parser_compatibility_smoke: reverse detected=1 location=reverse.gd:3")
	var source_root := "res://"
	var fixture_root := OS.get_environment("RELEASE_SEAL_SOURCE_ROOT")
	if not fixture_root.is_empty():
		source_root = fixture_root
	var inject_reverse := OS.get_environment("RELEASE_SEAL_INJECT_BARE_FREE") == "1"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--release-seal-root="):
			source_root = argument.trim_prefix("--release-seal-root=")
		if argument == "--release-seal-inject-bare-free":
			inject_reverse = true
	var count := Seal.scan_directory(source_root, patterns, failures)
	if count == 0:
		failures.append("production scan must not be empty")
	if inject_reverse:
		failures.append_array(Seal.scan_source(reverse, "reverse.gd", patterns))
	print("release_parser_compatibility_smoke: scanned=%d patterns=%d violations=%d" % [count, patterns.size(), failures.size()])
	for failure in failures:
		printerr("release_parser_compatibility_smoke: %s" % failure)
	if failures.is_empty():
		print("release_parser_compatibility_smoke: ok")
	quit(0 if failures.is_empty() else 1)
