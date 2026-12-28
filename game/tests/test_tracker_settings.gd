extends GutTest
## Injected listeners verify failure ordering without opening real ports.

const Client = preload("res://engine/tracker_client.gd")


class ListenerStub:
	extends RefCounted
	var result: Error = OK
	var port: int = 0
	var address: String = ""
	var closed: bool = false

	func bind(next_port: int, next_address: String) -> Error:
		port = next_port
		address = next_address
		return result

	func close() -> void:
		closed = true


var _client: Node
var _listeners: Array[RefCounted] = []
var _reject: bool = false


func before_each() -> void:
	_reject = false
	_listeners.clear()
	_client = autofree(Client.new(Callable(), _make_listener))
	_client._network_started = true
	Clock.set_fake_time(100)


func after_each() -> void:
	Clock.clear_fake_time()


func _make_listener() -> RefCounted:
	var listener: RefCounted = ListenerStub.new()
	listener.result = ERR_ALREADY_IN_USE if _reject else OK
	_listeners.append(listener)
	return listener


func test_failed_rebind_preserves_listener_mirror_and_connection() -> void:
	assert_true(_client.apply_settings(49020, false))
	_client.handle_message({"v": 1, "type": "hello"})
	_reject = true
	assert_false(_client.apply_settings(49021, true))
	assert_eq(_client._listener, _listeners[0])
	assert_false(_listeners[0].closed)
	assert_true(_listeners[1].closed)
	assert_eq(_client.get_status(), "connected")
	assert_false(_client.build_config()["mirror"])
	assert_eq(_client._game_port, 49020)


func test_successful_rebind_closes_old_socket_and_discards_stale_connection() -> void:
	assert_true(_client.apply_settings(49020, false))
	_client.handle_message({"v": 1, "type": "hello"})
	assert_true(_client.apply_settings(49021, true))
	assert_true(_listeners[0].closed)
	assert_false(_listeners[1].closed)
	assert_eq(_listeners[1].address, "127.0.0.1")
	assert_eq(_listeners[1].port, 49021)
	assert_eq(_client.get_status(), "disconnected")
	assert_true(_client.get_last_sent()["mirror"])
	_client.handle_message({"v": 1, "type": "hello"})
	assert_true(_client.get_last_sent()["mirror"], "Reconnect sends saved mirror config")


func test_audio_only_edit_does_not_resend_config_during_active_signing() -> void:
	assert_true(_client.apply_settings(49020, false))
	_client.expect("challenge", "CAT")
	assert_true(_client.apply_settings(49020, false))
	assert_eq(_client.get_last_sent()["type"], "expect")
	assert_eq(_listeners.size(), 1)


func test_mirror_only_edit_uses_existing_socket_and_reserved_port_is_rejected() -> void:
	assert_true(_client.apply_settings(49020, true))
	assert_true(_client.apply_settings(49020, false))
	assert_false(_client.get_last_sent()["mirror"])
	assert_eq(_listeners.size(), 1)
	assert_false(_client.apply_settings(47801, false))
	assert_false(_client.apply_settings(65536, false))
	assert_eq(_listeners.size(), 1)
