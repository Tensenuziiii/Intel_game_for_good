extends RefCounted
## Which play flow a level uses. A level opts in to Field Days with `"flow": "field_days"` in its file.
## For development, the environment variable FIELD_DAYS=1 forces the new flow on any level that has the data for it.

const CLASSIC := "classic"
const FIELD_DAYS := "field_days"

## Tests that cover the classic flow on a level that now uses Field Days set this.
static var force_classic := false

static func of(level: Dictionary) -> String:
	if force_classic:
		return CLASSIC
	var f := str(level.get("flow", CLASSIC))
	if f == FIELD_DAYS:
		return FIELD_DAYS
	if OS.get_environment("FIELD_DAYS") == "1" and level.has("field_days"):
		return FIELD_DAYS
	return CLASSIC

static func is_field_days(level: Dictionary) -> bool:
	return of(level) == FIELD_DAYS
