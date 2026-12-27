class_name SimFlow
extends RefCounted
## How many items a minute pass a place, measured from the last ones that did. Only for the player to
## read: it is no part of the game's state, and a loaded game measures anew.

## So many gaps between items are looked at: what comes by twos, threes, fours or sixes is counted evenly.
const GAPS := 12
const MEMORY := 40 * 30  ## ticks; what passed before that says nothing about now

var _at := PackedInt32Array()  ## the ticks when the last items passed, the oldest first


func note(tick: int) -> void:
	if _at.size() > GAPS:
		_at.remove_at(0)
	_at.append(tick)


## Items a minute. When they stop coming it sinks, and is 0 when nothing has passed for a while.
func per_minute(tick: int) -> float:
	var first := 0
	while first < _at.size() and tick - _at[first] > MEMORY:
		first += 1
	var gaps := _at.size() - 1 - first
	if gaps < 1:
		return 0.0
	var span := float(_at[-1] - _at[first])
	var silent := tick - _at[-1]
	if silent > 1.5 * span / gaps + 1.0:
		span += silent
	return gaps * 60.0 * SimWorld.TICK_RATE / maxf(span, 1.0)
