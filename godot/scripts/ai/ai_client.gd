extends Node
## Minimal Claude API client over raw HTTPS (GDScript has no Anthropic SDK).
## Region/feature-agnostic: send(system, messages) -> `replied` or `failed`.
## One request at a time; cancel() drops the one in flight.
##
## Credentials (first found wins, nothing is stored in the project):
##   1. env ANTHROPIC_API_KEY     -> "x-api-key" header
##   2. env ANTHROPIC_AUTH_TOKEN  -> "authorization: Bearer"
##   3. the `ant auth login` sign-in, read with
##      `ant auth print-credentials --access-token` (short-lived, re-read per request)
##
## Pass `messages` back exactly as received (assistant `content` arrays
## unchanged): the model's thinking blocks are only valid in an unedited history.

signal replied(content: Array, text: String, stop_reason: String)
signal failed(message: String)

const URL := "https://api.anthropic.com/v1/messages"
const API_VERSION := "2026-10-21"
# Server-side fallback: if a safety classifier declines, the API retries on a
# suitable fallback model inside the same call (`fallbacks: "default"`).
const FALLBACK_BETA := "server-side-fallback-2026-07-01"

@export var model := "claude-opus-5-5"
## low / medium / high / xhigh / max — thinking depth vs. reply time and cost.
@export var effort := "medium"
@export var max_tokens := 16000
@export var timeout_s := 120.0

var busy := false
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = timeout_s
	add_child(_http)
	_http.request_completed.connect(_on_completed)


func send(system: String, messages: Array) -> void:
	if busy:
		failed.emit("Still waiting for the previous answer.")
		return
	var auth := _auth_header()
	if auth == "":
		failed.emit("No Claude credentials found. Run `ant auth login` (or set ANTHROPIC_API_KEY), then restart the game.")
		return
	var body := {
		"model": model,
		"max_tokens": max_tokens,
		"output_config": {"effort": effort},
		"fallbacks": "default",
		"system": system,
		"messages": messages,
	}
	var headers := PackedStringArray([
		"content-type: application/json",
		"anthropic-version: " + API_VERSION,
		"anthropic-beta: " + FALLBACK_BETA,
		auth,
	])
	var err := _http.request(URL, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		failed.emit("Couldn't start the request (error %d)." % err)
		return
	busy = true


func cancel() -> void:
	if busy:
		_http.cancel_request()
		busy = false


# The token is never logged or saved. The `ant` call blocks for a moment, but it
# only runs when a message is sent and no env credential is set.
func _auth_header() -> String:
	var key := OS.get_environment("ANTHROPIC_API_KEY")
	if key != "":
		return "x-api-key: " + key
	var token := OS.get_environment("ANTHROPIC_AUTH_TOKEN")
	if token == "":
		var out: Array = []
		var args := ["auth", "print-credentials", "--access-token"]
		var exe := "ant"
		if OS.get_name() == "Windows":
			# Through cmd: finds ant.exe/.cmd on PATH, and a missing CLI just
			# returns an exit code instead of an engine error.
			exe = "cmd.exe"
			args = ["/c", "ant"] + args
		if OS.execute(exe, args, out) == 0 and not out.is_empty():
			token = String(out[0]).strip_edges()
	return ("authorization: Bearer " + token) if token != "" else ""


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not busy:
		return  # cancelled
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		failed.emit("Couldn't reach the Claude API (network error %d)." % result)
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if code != 200 or not data is Dictionary:
		var msg := "Claude API error %d" % code
		if data is Dictionary and data.get("error") is Dictionary:
			msg += ": " + str(data.error.get("message", ""))
		if code == 401:
			msg += "  (sign in again with `ant auth login`, or check ANTHROPIC_API_KEY)"
		failed.emit(msg)
		return
	var content: Array = data.get("content", [])
	var text := ""
	for b in content:
		# Only text blocks are shown; thinking/fallback blocks stay in `content`.
		if b is Dictionary and b.get("type") == "text":
			text += String(b.get("text", ""))
	replied.emit(content, text.strip_edges(), str(data.get("stop_reason", "")))
