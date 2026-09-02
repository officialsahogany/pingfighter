extends RefCounted

const STAR_GLYPH := "★"
const STAR_MIN := 1
const STAR_MAX := 5


static func star_text(star_rating: int) -> String:
	return STAR_GLYPH.repeat(clampi(star_rating, STAR_MIN, STAR_MAX))


static func format_name(display_name: String, star_rating: int) -> String:
	var normalized_name := display_name.strip_edges()
	var stars := star_text(star_rating)
	return stars if normalized_name.is_empty() else "%s %s" % [normalized_name, stars]
