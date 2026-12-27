extends Node
## Socket-free TrackerClient substitute. Tests control its status and inspect sent messages.

var status: String = "disconnected"
var sent: Array[Dictionary] = []


func is_tracker_connected() -> bool:
	return status != "disconnected"


func expect(challenge_id: String, letters: String) -> void:
	sent.append({"type": "expect", "challenge_id": challenge_id, "letters": letters})


func idle() -> void:
	sent.append({"type": "idle"})
