extends "res://engine/save_file.gd"
## Real temporary files with deterministic failures at transaction boundaries.

var fail_write: bool = false
var fail_commit: bool = false
var fail_restore: bool = false
var fail_backup: bool = false
var fail_read: bool = false
var writes: int = 0


func write_text(path: String, text: String) -> Error:
	writes += 1
	if fail_write:
		super.write_text(path, "partial")
		return ERR_FILE_CANT_WRITE
	return super.write_text(path, text)


func move(source: String, target: String) -> Error:
	if fail_commit and source.ends_with(".tmp"):
		return ERR_CANT_CREATE
	if fail_restore and source.ends_with(".previous"):
		return ERR_CANT_CREATE
	if fail_backup and target.ends_with(".previous"):
		return ERR_CANT_CREATE
	return super.move(source, target)


func read_text(path: String) -> Dictionary:
	return {"error": ERR_FILE_CANT_READ, "text": ""} if fail_read else super.read_text(path)
