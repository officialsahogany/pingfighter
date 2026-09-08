extends RefCounted

# One independent stream per process. Identity generation never draws from the
# global gameplay stream or Tower's serialized gameplay_rng_state.
static var _rng: RandomNumberGenerator

static func generate(prefix: String) -> String:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	return prefix + "%08x%08x%08x%08x" % [_rng.randi(), _rng.randi(), _rng.randi(), _rng.randi()]
