extends RefCounted
static func root() -> String:
	var p = OS.get_environment("OPENJ_DATA_DIR")
	if p.is_empty(): p = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(p)
	return p
static func write(name: String, data: Variant) -> bool:
	var path = root().path_join(name)
	var f = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(data))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK
static func read(name: String, fallback: Variant = {}) -> Variant:
	var path = root().path_join(name)
	if not FileAccess.file_exists(path): return fallback
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return fallback if data == null else data
