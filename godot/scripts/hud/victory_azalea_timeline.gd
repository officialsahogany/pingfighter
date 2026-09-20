extends RefCounted

# Shared local visual clock. ScoreboardState holds at HOLD_TIME until the
# Muhon presentation completes, then releases the existing exit animation.
const HOLD_TIME := 1.70
const END_TIME := 2.94
const EXIT_DURATION := END_TIME - HOLD_TIME
