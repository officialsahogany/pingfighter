extends RefCounted

# Same-source A/B switch. Both legs keep the original full event/boundary sync.
static var optimized: bool = OS.get_environment("STUTTER_M5_SYNC_BASELINE") != "1"
