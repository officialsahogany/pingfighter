extends RefCounted

# Shared ball/core entry points keep each event's identity, art and state owner.
# Saved stage/variant IDs remain untouched; the resolved skill variant keys caches.
const SanjeokIdentity := preload("res://scripts/tower_ascent/tower_sanjeok_combat_identity.gd")
const MonkeyIdentity := preload("res://scripts/tower_ascent/tower_monkey_combat_identity.gd")


static func skill_variant(registry: Object, stage: int, variant: String) -> String:
	if stage == 1:
		return SanjeokIdentity.skill_variant(registry, stage, variant)
	if stage == 2:
		return MonkeyIdentity.skill_variant(registry, stage, variant)
	return variant


static func route_legacy_deps(deps: Dictionary, registry: Object) -> Dictionary:
	SanjeokIdentity.route_legacy_deps(deps, registry)
	return MonkeyIdentity.route_legacy_deps(deps, registry)


static func skill_state(deps: Dictionary) -> Object:
	var sanjeok: Object = deps.get("tower_sanjeok_combat_state")
	return sanjeok if sanjeok != null else deps.get("tower_monkey_combat_state")
