extends RefCounted
const Save = preload("res://scripts/save_manager.gd")
const Validator = preload("res://scripts/pack_validator.gd")
static func catalog() -> Array:
	var result = [{"path": "res://data/packs/sample_original", "title": "OpenJ Original Sampler", "episodes": ["episodes/episode_0001.json"], "author": "OpenJ", "description": "60 original clues + final • CC0", "language": "en-US", "enabled": true}]
	var index = Save.read("collections.json", [])
	if index is Array: result.append_array(index)
	return result
static func load_episode(collection: Dictionary, index: int = 0) -> Dictionary:
	var path = collection.path.path_join(collection.episodes[index])
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if Validator.episode(data).is_empty(): return data
	return {}
static func import_pack(path: String) -> String:
	var files: Dictionary = {}
	if path.ends_with(".openjpack") or path.ends_with(".zip"):
		var guard = preload("res://scripts/zip_guard.gd").inspect(path)
		if not guard.is_empty(): return guard
		var zip = ZIPReader.new()
		if zip.open(path) != OK: return "Cannot open archive"
		var names = zip.get_files()
		if names.size() > 20002: return "Too many files"
		var total = 0
		for name in names:
			if name.ends_with("/"): continue
			if name.is_absolute_path() or ".." in name.split("/") or "\\" in name or ":" in name: return "Unsafe path"
			if not (name.ends_with(".json") or name == "LICENSE.txt"): return "Unexpected file type"
			var bytes = zip.read_file(name)
			total += bytes.size()
			if bytes.size() > 2000000 or total > 32000000: return "Unpacked size exceeds limit"
			var decoded = bytes.get_string_from_utf8()
			if decoded.to_utf8_buffer() != bytes: return "Invalid UTF-8"
			files[name] = decoded
		zip.close()
	elif path.ends_with(".json"):
		var raw = FileAccess.get_file_as_string(path)
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary and parsed.has("rounds"):
			files["manifest.json"] = JSON.stringify({"schema_version": "1.0", "id": "local", "title": parsed.get("title", "Imported episode"), "author": "Local", "episodes": ["episodes/episode.json"]})
			files["episodes/episode.json"] = raw
		else:
			files["manifest.json"] = raw
			if not parsed is Dictionary or not parsed.get("episodes") is Array: return "Invalid manifest"
			for name in parsed.episodes:
				if not name is String or name.is_absolute_path() or ".." in name or "\\" in name: return "Unsafe episode path"
				var full = path.get_base_dir().path_join(name)
				var f = FileAccess.open(full, FileAccess.READ)
				if not f or f.get_length() > 2000000: return "Missing/oversized episode"
				files[name] = f.get_as_text()
	else: return "Choose manifest.json, episode JSON, or .openjpack"
	var manifest = JSON.parse_string(files.get("manifest.json", ""))
	if not manifest is Dictionary or manifest.get("schema_version") != "1.0" or not manifest.get("episodes") is Array or manifest.episodes.is_empty(): return "Unsupported or invalid manifest"
	for name in manifest.episodes:
		if not name is String or not files.has(name): return "Episode missing"
		var errors = Validator.episode(JSON.parse_string(files[name]))
		if not errors.is_empty(): return str(name) + ": " + "; ".join(errors)
	var dest = Save.root().path_join("collections/" + str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(dest)
	for name in files:
		var out = dest.path_join(name)
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var f = FileAccess.open(out, FileAccess.WRITE)
		if not f: return "Cannot write imported pack"
		f.store_string(files[name])
	manifest.path = dest
	manifest.enabled = true
	var index = Save.read("collections.json", [])
	index.append(manifest)
	if not Save.write("collections.json", index): return "Index save failed"
	return "Imported: " + str(manifest.get("title", "Untitled"))
static func export_episode(e: Dictionary, path: String) -> String:
	var errors = Validator.episode(e)
	if not errors.is_empty(): return "; ".join(errors)
	var zip = ZIPPacker.new()
	if zip.open(path) != OK: return "Cannot create export"
	var m = {"schema_version": "1.0", "id": "local.authored", "title": e.get("title", "Authored pack"), "author": "Local author", "episodes": ["episodes/episode.json"]}
	zip.start_file("manifest.json")
	zip.write_file(JSON.stringify(m, "\t").to_utf8_buffer())
	zip.close_file()
	zip.start_file("episodes/episode.json")
	zip.write_file(JSON.stringify(e, "\t").to_utf8_buffer())
	zip.close_file()
	zip.close()
	return "Exported " + path
