class_name GameSession
extends RefCounted
## State that survives a scene change (title screen -> game, or reloading the game scene).

## When true, the game scene loads the saved game instead of starting a new one.
static var load_on_start := false
