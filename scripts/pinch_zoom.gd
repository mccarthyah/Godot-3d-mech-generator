extends Node
## Two-finger zoom shared by the studios. Add it as a child and connect
## [signal zoomed]; skip orbiting while [member busy] is set.

## Finger spacing relative to the previous event. Above 1 means zoom in.
signal zoomed(factor: float)

## True from the second finger landing until every finger has lifted. The first
## finger also drives the emulated mouse, which would otherwise orbit the view.
var busy := false
var _touches := {}


## Only touches that begin on the preview get here; the panel consumes its own.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		_touches[event.index] = event.position
		busy = busy or _touches.size() > 1
	elif event is InputEventMagnifyGesture:
		zoomed.emit(event.factor)


## Follow those fingers even when they move or lift over the panel.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		_touches.erase(event.index)
		busy = busy and not _touches.is_empty()
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var before := _spread()
		_touches[event.index] = event.position
		var after := _spread()
		if before > 1.0 and after > 1.0:
			zoomed.emit(after / before)


func _spread() -> float:
	if _touches.size() < 2:
		return 0.0
	var points := _touches.values()
	return (points[0] as Vector2).distance_to(points[1])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touches.clear()
		busy = false
