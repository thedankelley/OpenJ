extends RefCounted
signal partial_text(text: String)
signal final_text(text: String)
signal error(message: String)
func availability() -> Dictionary:
	return {"available": false, "reason": "Native speech bridge is not included in this alpha. Use shared-keyboard typing; no microphone is accessed."}
func start() -> void: error.emit(availability().reason)
func stop() -> void: pass
