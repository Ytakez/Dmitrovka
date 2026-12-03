extends RefCounted
# Музыка из выбранной папки: список файлов и загрузка звука с диска прямо во время игры.
# Движок Godot умеет читать mp3, ogg (Vorbis) и wav. Другие форматы (flac, m4a, aac, wma) пропускаются.

const EXT := ["mp3", "ogg", "wav"]
const MAX_FILES := 3000
const MAX_DEPTH := 4

var dir := ""
var tracks: Array[String] = []    # полные пути к файлам, по алфавиту


func scan(path: String) -> void:
	dir = path
	tracks = []
	if path == "" or not DirAccess.dir_exists_absolute(path):
		return
	_walk(path, 0)
	tracks.sort_custom(func(a: String, b: String) -> bool:
		return a.get_file().naturalnocasecmp_to(b.get_file()) < 0)


func _walk(path: String, depth: int) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	var subs: Array[String] = []
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not fn.begins_with("."):
			if d.current_is_dir():
				subs.append(path.path_join(fn))
			elif EXT.has(fn.get_extension().to_lower()):
				tracks.append(path.path_join(fn))
				if tracks.size() >= MAX_FILES:
					break
		fn = d.get_next()
	d.list_dir_end()
	if depth < MAX_DEPTH:
		for sd in subs:
			if tracks.size() >= MAX_FILES:
				return
			_walk(sd, depth + 1)


func title_of(path: String) -> String:
	return path.get_file().get_basename().replace("_", " ").strip_edges()


# Читает файл и отдаёт готовый поток, либо null, если формат не поддерживается или файл битый
func load_stream(path: String) -> AudioStream:
	match path.get_extension().to_lower():
		"mp3":
			var f := FileAccess.open(path, FileAccess.READ)
			if f == null:
				return null
			var s := AudioStreamMP3.new()
			s.data = f.get_buffer(f.get_length())
			return s if s.get_length() > 0.0 else null
		"ogg":
			var o := AudioStreamOggVorbis.load_from_file(path)
			return o if (o != null and o.get_length() > 0.0) else null
		"wav":
			return _load_wav(path)
	return null


# Простой разбор WAV (PCM 8/16 бит, моно или стерео)
func _load_wav(path: String) -> AudioStream:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 44:
		return null
	var b := f.get_buffer(f.get_length())
	if b.slice(0, 4).get_string_from_ascii() != "RIFF" or b.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var pos := 12
	var ch := 2
	var rate := 44100
	var bits := 16
	var fmt_ok := false
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var sz := b.decode_u32(pos + 4)
		var body := pos + 8
		if id == "fmt ":
			var tag := b.decode_u16(body)
			ch = b.decode_u16(body + 2)
			rate = b.decode_u32(body + 4)
			bits = b.decode_u16(body + 14)
			fmt_ok = (tag == 1 or tag == 0xFFFE) and (bits == 16 or bits == 8) and (ch == 1 or ch == 2)
		elif id == "data":
			if not fmt_ok:
				return null
			var end := mini(body + sz, b.size())
			var w := AudioStreamWAV.new()
			w.mix_rate = rate
			w.stereo = ch == 2
			var raw := b.slice(body, end)
			if bits == 16:
				w.format = AudioStreamWAV.FORMAT_16_BITS
			else:
				w.format = AudioStreamWAV.FORMAT_8_BITS
				for i in raw.size():
					raw[i] = (raw[i] + 128) & 255    # в WAV 8 бит без знака, в Godot — со знаком
			w.data = raw
			return w
		pos = body + sz + (sz & 1)
	return null
