extends RefCounted
## The Field Days clock. Time passes by actions, not by a timer: a conversation, an inspection or an observation
## spends one time unit. A day has three slots (morning, noon, evening) of `units_per_slot` units each.
## Pure logic, no scenes, so it can be tested without a screen.

signal slot_changed(day: int, slot: int)
signal day_changed(day: int)
signal finished

const SLOTS: Array[String] = ["morning", "noon", "evening"]

var days := 3
var units_per_slot := 2
var day := 1          # 1-based
var slot := 0         # index into SLOTS
var units_left := 2
var over := false

func setup(cfg: Dictionary) -> void:
	days = clampi(int(cfg.get("days", 3)), 1, 7)
	units_per_slot = clampi(int(cfg.get("units_per_slot", 2)), 1, 6)
	day = 1
	slot = 0
	units_left = units_per_slot
	over = false

func slot_name() -> String:
	return SLOTS[slot]

func label() -> String:
	return "Day %d of %d, %s" % [day, days, slot_name()]

## 0-based position in the whole run (day 1 morning = 0).
func index() -> int:
	return (day - 1) * SLOTS.size() + slot

func total_slots() -> int:
	return days * SLOTS.size()

## Spend time units. Returns true if the slot changed because of it.
func spend(units: int = 1) -> bool:
	if over:
		return false
	units_left -= units
	if units_left > 0:
		return false
	advance_slot()
	return true

## Move to the next slot (also used by "pass the time" and "go home").
func advance_slot() -> void:
	if over:
		return
	slot += 1
	units_left = units_per_slot
	if slot >= SLOTS.size():
		slot = 0
		day += 1
		if day > days:
			day = days
			slot = SLOTS.size() - 1
			units_left = 0
			over = true
			finished.emit()
			return
		day_changed.emit(day)
	slot_changed.emit(day, slot)

## True if an event with optional `day` and `slot` fields belongs to the current slot.
## An event with no day and no slot is not tied to the clock (it stays on its own timer).
func event_is_now(ev: Dictionary) -> bool:
	if not ev.has("day") and not ev.has("slot"):
		return false
	if ev.has("day") and int(ev["day"]) != day:
		return false
	if ev.has("slot") and str(ev["slot"]) != slot_name():
		return false
	return true

## The entry of a citizen's schedule for the current slot: the most specific key wins
## ("d2_evening", then "evening", then "default"). Returns {} if the person has no schedule.
func place_for(schedule: Dictionary) -> Dictionary:
	for key in ["d%d_%s" % [day, slot_name()], slot_name(), "default"]:
		if schedule.has(key):
			return schedule[key]
	return {}

func is_absent(schedule: Dictionary) -> bool:
	return bool(place_for(schedule).get("absent", false))
