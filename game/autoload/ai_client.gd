extends Node
## Talks to the AI service. Every call returns a Dictionary and never crashes:
## on any failure it returns {"ok": false, "error": "..."}.

signal health_changed(info: Dictionary)

const BASE_URL := "http://127.0.0.1:8765"
const CHAT_TIMEOUT := 8.0
const OTHER_TIMEOUT := 3.0

var service_up := false
var last_health: Dictionary = {}

func check_health() -> Dictionary:
	var res := await get_json("/health", OTHER_TIMEOUT)
	service_up = res.get("ok", false)
	last_health = res
	health_changed.emit(res)
	return res

func get_json(path: String, timeout: float) -> Dictionary:
	return await _request(path, HTTPClient.METHOD_GET, {}, timeout)

func post_json(path: String, body: Dictionary, timeout: float) -> Dictionary:
	return await _request(path, HTTPClient.METHOD_POST, body, timeout)

func _request(path: String, method: int, body: Dictionary, timeout: float) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = timeout
	add_child(req)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := req.request(BASE_URL + path, headers, method, payload)
	if err != OK:
		req.queue_free()
		return {"ok": false, "error": "request could not start (error %d)" % err}
	var result: Array = await req.request_completed
	req.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "network error %d" % result[0]}
	var parsed = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if result[1] != 200 or not (parsed is Dictionary):
		return {"ok": false, "error": "HTTP %d" % result[1]}
	var data: Dictionary = parsed
	data["ok"] = true
	return data
