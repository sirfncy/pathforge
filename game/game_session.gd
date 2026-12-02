class_name GameSession
extends RefCounted
## State that survives a scene change (title screen -> game, or reloading the game scene).

## When true, the game scene loads the saved game instead of starting a new one.
static var load_on_start := false
## Which save file to load ("" = the newest one this version can load).
static var load_path := ""
## Map seed for a new game (chosen on the title screen); 0 = the game's default map.
static var map_seed := 0
## Difficulty for a new game (SimWorld.difficulty).
static var difficulty := 0
