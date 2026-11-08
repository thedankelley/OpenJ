extends RefCounted
# Inspect central directory before ZIPReader can inflate a member.
static func inspect(path: String) -> String:
	var f = FileAccess.open(path, FileAccess.READ)
	if not f: return "Cannot read archive"
	if f.get_length() > 32000000: return "Archive exceeds 32 MB in-game import limit; use CLI importer"
	var data = f.get_buffer(f.get_length())
	var end = -1
	for i in range(data.size() - 22, maxi(-1, data.size() - 65558), -1):
		if data.decode_u32(i) == 0x06054b50:
			end = i
			break
	if end < 0: return "Missing ZIP directory"
	if data.decode_u16(end + 4) != 0 or data.decode_u16(end + 6) != 0: return "Multi-disk ZIP unsupported"
	var count = data.decode_u16(end + 10)
	var offset = data.decode_u32(end + 16)
	if count > 20002 or count == 65535: return "Too many members / ZIP64 unsupported"
	var total = 0
	var names = {}
	for _i in range(count):
		if offset + 46 > data.size() or data.decode_u32(offset) != 0x02014b50: return "Invalid ZIP directory"
		var flags = data.decode_u16(offset + 8)
		var packed = data.decode_u32(offset + 20)
		var unpacked = data.decode_u32(offset + 24)
		var name_len = data.decode_u16(offset + 28)
		var extra_len = data.decode_u16(offset + 30)
		var comment_len = data.decode_u16(offset + 32)
		if flags & 1: return "Encrypted ZIP unsupported"
		if offset + 46 + name_len + extra_len + comment_len > data.size(): return "Truncated ZIP directory"
		var bytes = data.slice(offset + 46, offset + 46 + name_len)
		var name = bytes.get_string_from_utf8()
		if name.to_utf8_buffer() != bytes: return "Invalid UTF-8 member name"
		if name.is_absolute_path() or ".." in name.split("/") or "\\" in name or ":" in name or name.contains(String.chr(0)): return "Unsafe ZIP path"
		if names.has(name): return "Duplicate ZIP path"
		names[name] = true
		var unix_mode = data.decode_u32(offset + 38) >> 16
		if unix_mode & 0xF000 == 0xA000: return "Symbolic links forbidden"
		if unpacked > 2000000 or (unpacked > 100000 and unpacked > maxi(1, packed) * 200): return "Oversized or suspiciously compressed member"
		total += unpacked
		if total > 32000000: return "Unpacked archive exceeds 32 MB; use CLI importer"
		offset += 46 + name_len + extra_len + comment_len
	return ""
