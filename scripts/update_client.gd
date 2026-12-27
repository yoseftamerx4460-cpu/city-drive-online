extends Node
## In-game update: check a version manifest, download the APK with resume, verify
## the checksum, then hand it to the Updater plugin for install.
##
## Nothing here runs until MANIFEST_URL is set. The hosting repo is not decided
## yet, so the constant stays empty and check() returns immediately.
##
## What it does when it never finishes: the partial file and its .meta sidecar
## stay on disk, so the next launch (or the next attempt) resumes from the byte
## it stopped at instead of starting over. After MAX_ATTEMPTS it gives up with a
## readable reason and leaves the partial in place.

signal state_changed(state: int)
signal progress(done: int, total: int)
signal update_available(info: Dictionary)
signal ready_to_install(path: String)
signal failed(reason: String)

const BuildInfo = preload("res://scripts/build_info.gd")

## Empty until the release host is decided. When set, it must point at a JSON:
##   {"version_code": 45, "apk_url": "https://...", "sha256": "hex", "size": 123}
const MANIFEST_URL: String = ""

const CHECK_TIMEOUT_MS: int = 15000
const STALL_MS: int = 8000           # no bytes for this long = the connection is dead
const MAX_ATTEMPTS: int = 5
const CHUNK: int = 65536

enum State { IDLE, CHECKING, DOWNLOADING, VERIFYING, READY, FAILED }

var state: int = State.IDLE
var info: Dictionary = {}
var _last_reason: String = ""

var _http: HTTPRequest
var _client: HTTPClient
var _file: FileAccess
var _hash: HashingContext
var _url: String = ""
var _host: String = ""
var _port: int = 443
var _tls: bool = true
var _path: String = ""
var _redirects: int = 0
var _headers_done: bool = false
var _have: int = 0          # bytes already on disk when this attempt started
var _total: int = 0
var _last_byte_ms: int = 0
var _attempts: int = 0
var _retry_at: int = 0
var _retry_pending: bool = false
var _expect_sha: String = ""
var _expect_size: int = 0

const PART := "user://update/update.apk.part"
const FINAL := "user://update/update.apk"
const META := "user://update/update.meta"


func _ready() -> void:
	set_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://update"))


func _set_state(s: int) -> void:
	state = s
	state_changed.emit(s)


## Ask the host what the newest build is. Does nothing while MANIFEST_URL is empty.
func check() -> void:
	var url: String = MANIFEST_URL
	if OS.has_environment("CD_UPDATE_MANIFEST"):
		url = OS.get_environment("CD_UPDATE_MANIFEST")   # probe hook, same idea as CAR_POOL_R
	if url.is_empty():
		return
	if state == State.CHECKING or state == State.DOWNLOADING:
		return
	if not is_inside_tree():
		check.call_deferred()   # HTTPRequest refuses to start outside the tree
		return
	_set_state(State.CHECKING)
	_http = HTTPRequest.new()
	_http.timeout = float(CHECK_TIMEOUT_MS) / 1000.0
	add_child(_http)
	_http.request_completed.connect(_on_manifest)
	var err: int = _http.request(url)
	if err != OK:
		_fail("manifest request could not start (%d)" % err)


func _on_manifest(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if is_instance_valid(_http):
		_http.queue_free()
	if code != 200:
		_fail("manifest answered %d" % code)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("manifest is not a JSON object")
		return
	var d: Dictionary = parsed
	var code_new: int = int(d.get("version_code", 0))
	var url: String = String(d.get("apk_url", ""))
	var sha: String = String(d.get("sha256", "")).to_lower()
	var size: int = int(d.get("size", 0))
	if code_new <= BuildInfo.CODE:
		_set_state(State.IDLE)   # nothing to do, quietly
		return
	if url.is_empty() or sha.length() != 64 or size <= 0:
		_fail("manifest is missing apk_url, sha256 or size")
		return
	info = d
	_expect_sha = sha
	_expect_size = size
	update_available.emit(d)


## Start (or resume) the download. Safe to call again after a failure.
func start_download() -> void:
	if _expect_sha.is_empty():
		_fail("no manifest yet")
		return
	_url = String(info.get("apk_url", ""))
	_attempts = 0
	_begin_attempt()


func _begin_attempt() -> void:
	_attempts += 1
	_headers_done = false
	if not _split_url(_url):
		_fail("bad apk url")
		return
	var part_abs: String = ProjectSettings.globalize_path(PART)
	_have = 0
	if FileAccess.file_exists(PART) and _meta_matches():
		var existing: FileAccess = FileAccess.open(PART, FileAccess.READ)
		if existing != null:
			_have = int(existing.get_length())
			existing.close()
	else:
		DirAccess.remove_absolute(part_abs)   # a partial for another build is useless
	_write_meta()

	# hash what is already on disk so a resumed file still ends with a verified checksum
	_hash = HashingContext.new()
	_hash.start(HashingContext.HASH_SHA256)
	if _have > 0:
		var pre: FileAccess = FileAccess.open(PART, FileAccess.READ)
		if pre == null:
			_fail("cannot read the partial download")
			return
		while not pre.eof_reached():
			var b: PackedByteArray = pre.get_buffer(CHUNK)
			if b.size() > 0:
				_hash.update(b)
		pre.close()

	if not FileAccess.file_exists(PART):
		var created: FileAccess = FileAccess.open(PART, FileAccess.WRITE)
		if created == null:
			_fail("cannot create the download file")
			return
		created.close()
	_file = FileAccess.open(PART, FileAccess.READ_WRITE)
	if _file == null:
		_fail("cannot open the download file")
		return
	_file.seek_end()

	_total = _expect_size
	_client = HTTPClient.new()
	var err: int = _client.connect_to_host(_host, _port, TLSOptions.client() if _tls else null)
	if err != OK:
		_fail("cannot reach the host (%d)" % err)
		return
	_set_state(State.DOWNLOADING)
	_last_byte_ms = Time.get_ticks_msec()
	set_process(true)
	progress.emit(_have, _total)


func _process(_dt: float) -> void:
	var now: int = Time.get_ticks_msec()
	if _retry_pending:
		if now >= _retry_at:
			_retry_pending = false
			_begin_attempt()
		return
	if state == State.DOWNLOADING and _total > 0 and _have >= _total:
		_finish()   # every promised byte is in; do not wait for the socket to close
		return
	if _client == null:
		set_process(false)
		return
	_client.poll()
	match _client.get_status():
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING:
			pass
		HTTPClient.STATUS_CONNECTED:
			if _redirects > 4:
				_fail("too many redirects")
				return
			_client.request_raw(HTTPClient.METHOD_GET, _path, _range_headers(), PackedByteArray())
			_client.poll()
		HTTPClient.STATUS_REQUESTING:
			pass
		HTTPClient.STATUS_BODY:
			_pump()
		HTTPClient.STATUS_DISCONNECTED:
			if state == State.DOWNLOADING:
				_finish()   # the host closed the body; verify what we have
	if now - _last_byte_ms > STALL_MS and state == State.DOWNLOADING:
		_retry("the download stopped sending data")


func _pump() -> void:
	if _total > 0 and _have >= _total:
		_finish()
		return
	# the response headers must be handled once per response, not once per chunk:
	# doing it per chunk reset the write position and the hash on every read
	if not _headers_done:
		_headers_done = true
		var code: int = _client.get_response_code()
		if code == 301 or code == 302 or code == 303 or code == 307 or code == 308:
			var lh: Dictionary = _client.get_response_headers_as_dictionary()
			var loc: String = String(lh.get("Location", lh.get("location", "")))
			_client.close()
			if loc.is_empty() or not _split_url(loc):
				_fail("redirect without a usable location")
				return
			_redirects += 1
			_headers_done = false
			_have = 0
			_file.seek(0)
			_file.flush()
			return
		if code == 416:
			_finish()   # the host thinks we already have everything
			return
		if code != 200 and code != 206:
			_fail("download answered %d" % code)
			return
		if code == 200 and _have > 0:
			# the host ignored our Range header, so the bytes on disk are worthless
			_have = 0
			_file.seek(0)
			_file.flush()
			_hash = HashingContext.new()
			_hash.start(HashingContext.HASH_SHA256)
		_total = _content_total()

	var chunk: PackedByteArray = _client.read_response_body_chunk()
	if chunk.size() > 0:
		_file.store_buffer(chunk)
		_hash.update(chunk)
		_have += chunk.size()
		_last_byte_ms = Time.get_ticks_msec()
		progress.emit(_have, _total)
	elif _client.get_status() != HTTPClient.STATUS_BODY:
		_finish()


func _finish() -> void:
	_client.close()
	set_process(false)
	if _file != null:
		_file.flush()
		_file.close()
		_file = null
	_set_state(State.VERIFYING)
	if _have != _expect_size:
		_retry("got %d of %d bytes" % [_have, _expect_size])
		return
	var digest: PackedByteArray = _hash.finish()
	var hex: String = digest.hex_encode().to_lower()
	print("update: sha got=%s want=%s bytes=%d" % [hex, _expect_sha, _have])
	if hex != _expect_sha:
		# a wrong hash means the bytes are bad: throw them away rather than resume them
		if OS.has_environment("CD_UPDATE_KEEP_BAD"):
			_fail("checksum mismatch (kept for inspection)")
			return
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PART))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(META))
		_fail("checksum mismatch")
		return
	var err: int = DirAccess.rename_absolute(ProjectSettings.globalize_path(PART), ProjectSettings.globalize_path(FINAL))
	if err != OK:
		_fail("downloaded but could not be moved into place (%d)" % err)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(META))
	_set_state(State.READY)
	ready_to_install.emit(ProjectSettings.globalize_path(FINAL))


## Hand the APK to the Android plugin. On desktop this reports what it would do.
func install() -> String:
	var apk: String = ProjectSettings.globalize_path(FINAL)
	if not FileAccess.file_exists(FINAL):
		return "no-file"
	if not Engine.has_singleton("Updater"):
		return "no-plugin"
	var u: Object = Engine.get_singleton("Updater")
	if not u.canInstall():
		u.openInstallSettings()
		return "needs-permission"
	return String(u.install(apk))


func _retry(reason: String) -> void:
	if _client != null:
		_client.close()
		_client = null
	if _file != null:
		_file.flush()
		_file.close()
		_file = null
	set_process(false)
	if _attempts >= MAX_ATTEMPTS:
		_fail(reason + " after %d attempts; the partial file is kept and will resume next time" % _attempts)
		return
	_last_reason = reason
	print("update: attempt %d stopped at %d bytes (%s)" % [_attempts, _have, reason])
	# the partial stays: the next attempt resumes from the byte it stopped at
	_retry_at = Time.get_ticks_msec() + 1000 * _attempts
	_retry_pending = true
	_set_state(State.DOWNLOADING)
	set_process(true)


func _fail(reason: String) -> void:
	_last_reason = reason
	if _client != null:
		_client.close()
		_client = null
	if _file != null:
		_file.close()
		_file = null
	set_process(false)
	_set_state(State.FAILED)
	failed.emit(reason)


func last_reason() -> String:
	return _last_reason


func _range_headers() -> PackedStringArray:
	var h: PackedStringArray = ["User-Agent: CityDrive/%s" % BuildInfo.NAME]
	if _have > 0:
		h.append("Range: bytes=%d-" % _have)
	return h


func _content_total() -> int:
	var hdrs: Dictionary = _client.get_response_headers_as_dictionary()
	var cr: String = String(hdrs.get("Content-Range", hdrs.get("content-range", "")))
	if not cr.is_empty():
		var slash: int = cr.find("/")
		if slash >= 0:
			var t: String = cr.substr(slash + 1).strip_edges()
			if t.is_valid_int():
				return int(t)
	var cl: String = String(hdrs.get("Content-Length", hdrs.get("content-length", "")))
	if cl.is_valid_int():
		return _have + int(cl)
	return _expect_size


func _write_meta() -> void:
	var f: FileAccess = FileAccess.open(META, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"sha256": _expect_sha, "size": _expect_size, "url": _url}))
	f.close()


func _meta_matches() -> bool:
	if not FileAccess.file_exists(META):
		return false
	var f: FileAccess = FileAccess.open(META, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	return String(d.get("sha256", "")) == _expect_sha and String(d.get("url", "")) == _url


## Split a URL into the pieces HTTPClient wants. Returns false if it is not http(s).
func _split_url(url: String) -> bool:
	var rest: String = url
	_tls = true
	if rest.begins_with("https://"):
		rest = rest.substr(8)
	elif rest.begins_with("http://"):
		rest = rest.substr(7)
		_tls = false
	else:
		return false
	var slash: int = rest.find("/")
	if slash < 0:
		_host = rest
		_path = "/"
	else:
		_host = rest.substr(0, slash)
		_path = rest.substr(slash)
	_port = 443 if _tls else 80
	var colon: int = _host.find(":")
	if colon >= 0:
		_port = int(_host.substr(colon + 1))
		_host = _host.substr(0, colon)
	return not _host.is_empty()
