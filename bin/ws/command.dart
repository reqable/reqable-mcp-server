import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:mcp_dart/mcp_dart.dart';
import 'package:reqable_mcp_server/utils/json.dart';

class CommandWebSocket {

  final String host;
  final int port;
  final HttpClient _client = HttpClient();

  int _reconnectAttempts = 0;
  bool _connecting = false;
  bool _closed = false;
  Timer? _reconnectTimer;
  WebSocket? _socket;
  Implementation? _implementation;

  CommandWebSocket(this.host, this.port);

  void connect() {
    _connect();
  }

  set implementation(Implementation? value) {
    _implementation = value;
    if (value != null) {
      _sendClientConnectMessage(value);
    }
  }

  void reconnectIfNeeded() {
    _reconnectAttempts = 0;
    _connect();
  }

  void close() {
    if (_closed) {
      return;
    }
    _closed = true;
    _reconnectTimer?.cancel();
    _client.close(force: true);
    _socket?.close();
    _socket = null;
  }

  void _connect() {
    if (_closed || _connecting || _socket != null) {
      return;
    }
    _reconnectTimer?.cancel();
    _connecting = true;
    WebSocket.connect(
      'ws://$host:$port/mcp/command',
      customClient: _client,
    ).then((WebSocket socket) {
      _connecting = false;
      if (_closed) {
        socket.close();
        return;
      }
      _reconnectAttempts = 0;
      _socket = socket;
      socket.pingInterval = const Duration(seconds: 60);
      socket.listen(
        (dynamic message) {
          final CommandMessage command = CommandMessage.fromMessage(message);
          switch (command.name) {
            case 'shutdown':
              exit(0);
          }
        },
        onDone: () {
          _onDisconnected(socket);
        },
        onError: (error) {
          _onDisconnected(socket);
        },
      );
      final Implementation? implementation = _implementation;
      if (implementation != null) {
        _sendClientConnectMessage(implementation);
      }
    }).catchError((error) {
      _connecting = false;
      _reconnect();
    });
  }

  void _onDisconnected(WebSocket socket) {
    if (!identical(_socket, socket)) {
      return;
    }
    _socket = null;
    _reconnect();
  }

  void _reconnect() {
    if (_closed) {
      return;
    }
    _reconnectAttempts++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: min(30 * _reconnectAttempts, 300)), () {
      _connect();
    });
  }

  void _sendClientConnectMessage(Implementation implementation) {
    _socket?.add(json.encode(CommandMessage(
      name: 'connect',
      payload: {
        ...implementation.toJson(),
        'launchAt': DateTime.now().millisecondsSinceEpoch,
      },
    )));
  }

}

class CommandMessage {

  final String name;
  final Map<String, dynamic>? payload;

  const CommandMessage({
    required this.name,
    this.payload
  });

  factory CommandMessage.fromMessage(String message) {
    final Map<String, dynamic>? jsonMap = json.tryDecode(message);
    if (jsonMap == null) {
      return CommandMessage(
        name: message
      );
    }
    final String? name = jsonMap['name'];
    if (name == null || name.isEmpty) {
      return CommandMessage(
        name: message
      );
    }
    return CommandMessage(
      name: name,
      payload: jsonMap['payload'],
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'payload': payload,
  };

}