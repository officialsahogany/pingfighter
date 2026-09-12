extends RefCounted

# Keep optional copy separate through the existing character-info text cache.
# Only the final tooltip owner knows the actual width and available row budget.
const FINE_PRINT_SEPARATOR := "\u001fMUGONG_FINE_PRINT\u001f"


static func pack_detail(detail: String, fine_print: String) -> String:
	return detail if fine_print.is_empty() else detail + FINE_PRINT_SEPARATOR + fine_print


static func unpack_detail(packed: String) -> Dictionary:
	var split_at := packed.find(FINE_PRINT_SEPARATOR)
	if split_at < 0:
		return {"detail": packed, "fine_print": ""}
	return {
		"detail": packed.substr(0, split_at),
		"fine_print": packed.substr(split_at + FINE_PRINT_SEPARATOR.length()),
	}


# GRT-021: optional copy is atomic. Count the rows actually handed to the drawer;
# a clipped prefix must never be mistaken for a fully displayed fine_print.
static func append_fine_print(body_lines: Array, fine_lines: Array, line_limit: int) -> Dictionary:
	var lines := body_lines.duplicate()
	var appended := 0
	if not fine_lines.is_empty() and lines.size() + 1 + fine_lines.size() <= line_limit:
		lines.append("")
		lines.append_array(fine_lines)
		appended = fine_lines.size()
	assert(appended == 0 or appended == fine_lines.size())
	assert(lines.size() <= line_limit)
	return {
		"lines": lines,
		"body_line_count": body_lines.size(),
		"fine_print_source_line_count": fine_lines.size(),
		"fine_print_appended_line_count": appended,
		"fine_print_omitted": not fine_lines.is_empty() and appended == 0,
		"appended_line_count": lines.size(),
		"line_limit": line_limit,
	}
