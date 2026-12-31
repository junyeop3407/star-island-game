extends RefCounted

var _lock: FileAccess
var _path: String


func acquire(dir: String, wait_ms: int = 2000) -> bool:
	var path: String = dir.path_join("running.lock")
	if _lock != null:
		return _path == path
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return true

	var deadline: int = Time.get_ticks_msec() + maxi(wait_ms, 0)
	var token: String = Crypto.new().generate_random_bytes(16).hex_encode()
	while true:
		var create_failed: bool = false
		# 읽기 전용이면 주인이 없어도 지울 수 없어 게임이 영영 안 켜진다.
		if FileAccess.file_exists(path) and FileAccess.get_read_only_attribute(path):
			FileAccess.set_read_only_attribute(path, false)
		# Windows에서는 열린 파일을 삭제할 수 없다. 남은 파일만 지운다.
		if not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK:
			var handle: FileAccess = FileAccess.open(path, FileAccess.WRITE_READ)
			if handle != null:
				if not handle.store_string(token):
					handle.close()
					return true
				handle.flush()
				OS.delay_msec(50)
				handle.seek(0)
				if handle.get_as_text() == token:
					_lock = handle
					_path = path
					return true
				handle.close()
				return false
			create_failed = true
		var remaining: int = deadline - Time.get_ticks_msec()
		if remaining <= 0:
			# 잠금 자체를 만들 수 없는 환경에서는 게임을 허용한다.
			return create_failed and not FileAccess.file_exists(path)
		OS.delay_msec(mini(50, remaining))
	return false


func release() -> void:
	if _lock != null:
		_lock.close()
		_lock = null
		DirAccess.remove_absolute(_path)
		_path = ""
