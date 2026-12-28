extends RefCounted
## File operations kept separate so tests can inject write and rename failures.


## Reads a whole file, reporting open/read errors separately from empty content.
func read_text(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": FileAccess.get_open_error(), "text": ""}
	var text: String = file.get_as_text()
	var error: Error = file.get_error()
	file.close()
	return {"error": OK if error == ERR_FILE_EOF else error, "text": text}


## Writes and flushes a temporary file before it can replace the committed save.
func write_text(path: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return error


## True for an existing file, including one that could not be read.
func exists(path: String) -> bool:
	return FileAccess.file_exists(path)


## Moves a file; callers ensure the destination does not already contain a save.
func move(source: String, target: String) -> Error:
	return DirAccess.rename_absolute(source, target)


## Removes a stale transaction file, never the committed save.
func remove(path: String) -> Error:
	return DirAccess.remove_absolute(path) if exists(path) else OK


## Restores the previous committed save if a process stopped between the two renames.
func recover(path: String) -> Error:
	if not exists(path) and exists(path + ".previous"):
		return move(path + ".previous", path)
	return OK


## Commits a complete temporary file, keeping the previous save until the swap succeeds.
func commit(path: String, text: String) -> Error:
	var error: Error = recover(path)
	if error != OK:
		return error
	var temporary: String = path + ".tmp"
	var previous: String = path + ".previous"
	error = write_text(temporary, text)
	if error != OK:
		return error
	# Godot on Windows removes an existing rename destination before moving the source.
	# Move the old save aside first; load can recover this copy after an interruption.
	error = remove(previous)
	if error != OK:
		return error
	var had_save: bool = exists(path)
	if had_save:
		error = move(path, previous)
		if error != OK:
			return error
	error = move(temporary, path)
	if error != OK:
		if had_save:
			move(previous, path)
		return error
	remove(previous)
	return OK
