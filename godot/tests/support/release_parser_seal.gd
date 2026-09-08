extends RefCounted

const PATTERN_PATH := "res://tools/release_parser_patterns.json"
const EXCLUDED_DIRS := [".godot", ".git", "builds", "tools", "tests", "developtool"]


# Preserve offsets and line numbers while hiding comments and string literals.
# Literal contents are marked rather than blanked, so free("text") is not
# accidentally reinterpreted as the zero-argument call we are sealing.
static func mask_non_code(source: String) -> String:
	var result := source.to_utf8_buffer()
	var index := 0
	while index < result.size():
		var current := result[index]
		if current == 35:
			while index < result.size() and result[index] != 10:
				result[index] = 32
				index += 1
		elif current == 34 or current == 39:
			var quote_size := 1
			if index + 2 < result.size() and result[index + 1] == current and result[index + 2] == current:
				quote_size = 3
			for offset in range(quote_size):
				result[index + offset] = 95
			index += quote_size
			while index < result.size():
				if result[index] == 92 and index + 1 < result.size():
					result[index] = 95
					index += 1
					if result[index] != 10:
						result[index] = 95
					index += 1
					continue
				var closing := result[index] == current
				if closing and quote_size == 3:
					closing = index + 2 < result.size() and result[index + 1] == current and result[index + 2] == current
				if closing:
					for offset in range(quote_size):
						result[index + offset] = 95
					index += quote_size
					break
				if result[index] != 10:
					result[index] = 95
				index += 1
		else:
			index += 1
	return result.get_string_from_utf8()


static func scan_source(source: String, path: String, patterns: Array) -> Array[String]:
	var findings: Array[String] = []
	var masked := mask_non_code(source)
	for entry: Dictionary in patterns:
		var pattern := RegEx.new()
		if pattern.compile(String(entry["regex"])) != OK:
			findings.append("invalid release pattern: %s" % entry["id"])
			continue
		for hit: RegExMatch in pattern.search_all(masked):
			# Whitespace before a member call is still qualified GDScript.
			if String(entry["id"]) == "GDR001_BARE_FREE" and masked.left(hit.get_start()).strip_edges().ends_with("."):
				continue
			var line_number := masked.left(hit.get_start()).count("\n") + 1
			findings.append("%s:%d %s" % [path, line_number, entry["id"]])
	return findings


static func scan_directory(path: String, patterns: Array, findings: Array[String]) -> int:
	var directory := DirAccess.open(path)
	if directory == null:
		findings.append("unreadable production directory: %s" % path)
		return 0
	var count := 0
	for file_name in directory.get_files():
		if file_name.ends_with(".gd"):
			var child := path.path_join(file_name)
			var file := FileAccess.open(child, FileAccess.READ)
			if file == null:
				findings.append("unreadable production script: %s" % child)
				continue
			findings.append_array(scan_source(file.get_as_text(), child, patterns))
			count += 1
	for dir_name in directory.get_directories():
		if not dir_name.begins_with(".") and not dir_name in EXCLUDED_DIRS:
			count += scan_directory(path.path_join(dir_name), patterns, findings)
	return count
