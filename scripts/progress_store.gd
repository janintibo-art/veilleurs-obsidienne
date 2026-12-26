extends RefCounted
## Versioned checkpoint file, with an integrity digest and a checked backup.
## Never serialize a live scene, player coordinate, executable object or path
## from the file. Only a strictly validated stage and discovery flags.

const SCHEMA := 1
const MAX_BYTES := 16384
const LAST_STAGE := 10
const LABELS := [
	"Départ du temple","Relique découverte","Ravin franchi","Passerelle éveillée",
	"Contrepoids aligné","Observatoire ouvert","Chambre des résonances",
	"Rayon aligné","Citerne des Veilleurs","Bassins équilibrés","Archive du Sillage"
]
var path := "user://progress_v1.json"

func _init(file_path: String = "user://progress_v1.json") -> void:
	path = file_path

func _integer(value: Variant, lo: int, hi: int) -> bool:
	if not (value is int or value is float): return false
	var number := float(value)
	return is_finite(number) and number == floorf(number) and number>=lo and number<=hi

func validate(data: Variant) -> Dictionary:
	if not data is Dictionary: return {}
	if not _integer(data.get("schema"),SCHEMA,SCHEMA): return {}
	if not _integer(data.get("stage"),0,LAST_STAGE): return {}
	if not _integer(data.get("seconds"),0,315360000): return {}
	if not _integer(data.get("respawns"),0,10000000): return {}
	if not data.get("optical_clue") is bool or not data.get("water_clue") is bool: return {}
	var stage := int(data["stage"])
	if bool(data["optical_clue"]) and stage<6: return {}
	if bool(data["water_clue"]) and stage<8: return {}
	return {"schema":SCHEMA,"stage":stage,"optical_clue":bool(data["optical_clue"]),
		"water_clue":bool(data["water_clue"]),"seconds":int(data["seconds"]),"respawns":int(data["respawns"])}

func _read_raw(file_path: String) -> String:
	if not FileAccess.file_exists(file_path): return ""
	var file := FileAccess.open(file_path,FileAccess.READ)
	if file==null: return ""
	if file.get_length()>MAX_BYTES:
		file.close()
		return ""
	var raw := file.get_as_text()
	file.close()
	return raw

func _decode(raw: String) -> Dictionary:
	if raw.is_empty(): return {}
	var parser := JSON.new()
	if parser.parse(raw)!=OK: return {}
	var envelope: Variant = parser.data
	if not envelope is Dictionary: return {}
	if not envelope.get("payload") is String or not envelope.get("sha256") is String: return {}
	var payload := str(envelope["payload"])
	if payload.sha256_text()!=str(envelope["sha256"]): return {}
	if parser.parse(payload)!=OK: return {}
	return validate(parser.data)

func load_progress() -> Dictionary:
	var primary := _decode(_read_raw(path))
	if not primary.is_empty(): return {"data":primary,"origin":"primary"}
	var backup := _decode(_read_raw(path+".bak"))
	if not backup.is_empty(): return {"data":backup,"origin":"backup"}
	return {"data":{},"origin":"invalid" if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") else "empty"}

func _write_raw(file_path: String, raw: String) -> bool:
	var file := FileAccess.open(file_path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(raw)
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	return ok and _read_raw(file_path)==raw

func _rename(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from),ProjectSettings.globalize_path(to))==OK

func write_progress(data: Dictionary) -> bool:
	var clean := validate(data)
	if clean.is_empty(): return false
	var payload := JSON.stringify(clean)
	var raw := JSON.stringify({"payload":payload,"sha256":payload.sha256_text()})
	var temporary := path+".tmp"
	if not _write_raw(temporary,raw) or _decode(_read_raw(temporary))!=clean: return false
	var previous := _read_raw(path)
	# Never replace a good backup with a corrupt primary.
	if not _decode(previous).is_empty():
		var backup_temp := path+".bak.tmp"
		if not _write_raw(backup_temp,previous): return false
		if not _rename(backup_temp,path+".bak"): return false
		if _decode(_read_raw(path+".bak")).is_empty(): return false
	# Same-directory replacement. On failure retain the previous known-good
	# generation or its backup; never deliberately remove the primary first.
	if not _rename(temporary,path): return false
	return _decode(_read_raw(path))==clean

func stage_label(stage: int) -> String:
	return LABELS[clampi(stage,0,LAST_STAGE)]
