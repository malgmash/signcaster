extends RefCounted
## Small socket adapter so port changes can be tested without opening real sockets.

var _socket: PacketPeerUDP = PacketPeerUDP.new()


## Binds only the explicitly supplied local address.
func bind(port: int, address: String) -> Error:
	return _socket.bind(port, address)


## Releases this listener.
func close() -> void:
	_socket.close()


## Number of datagrams ready to receive.
func get_available_packet_count() -> int:
	return _socket.get_available_packet_count()


## Receives the next datagram.
func get_packet() -> PackedByteArray:
	return _socket.get_packet()
