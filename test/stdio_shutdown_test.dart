import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../bin/ws/command.dart';

void main() {
  Future<void> checkShutdown(Future<void> Function(HttpRequest request) setup) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requestReceived = Completer<HttpRequest>();
    server.listen((request) {
      requestReceived.complete(request);
    });

    Process? process;
    try {
      process = await Process.start(
        Platform.resolvedExecutable,
        ['run', 'bin/main.dart', '--host', '127.0.0.1', '--port', '${server.port}'],
      );
      process.stdout.drain<void>();
      process.stderr.drain<void>();

      final request = await requestReceived.future.timeout(const Duration(seconds: 10));
      await setup(request);
      await process.stdin.close();
      expect(await process.exitCode.timeout(const Duration(seconds: 8)), 0);
    } finally {
      process?.kill();
      if (process != null) {
        await process.exitCode;
      }
      await server.close(force: true);
    }
  }

  test('exits after stdin closes while reconnect is scheduled', () async {
    await checkShutdown((request) async {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
  });

  test('exits after stdin closes with a connected command socket', () async {
    await checkShutdown((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.listen((_) {});
    });
  });

  test('exits after stdin closes during a command socket handshake', () async {
    await checkShutdown((request) async {});
  });

  test('does not start overlapping command socket handshakes', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final firstRequest = Completer<void>();
    var requests = 0;
    server.listen((request) {
      requests++;
      if (!firstRequest.isCompleted) {
        firstRequest.complete();
      }
    });
    final commandSocket = CommandWebSocket('127.0.0.1', server.port);
    try {
      commandSocket.connect();
      await firstRequest.future.timeout(const Duration(seconds: 10));
      commandSocket.reconnectIfNeeded();
      commandSocket.reconnectIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(requests, 1);
    } finally {
      commandSocket.close();
      await server.close(force: true);
    }
  });

  test('exits after stdin closes during an API request', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final apiRequest = Completer<void>();
    server.listen((request) {
      if (request.uri.path == '/mcp/command') {
        request.response.statusCode = HttpStatus.serviceUnavailable;
        request.response.close();
      } else if (request.uri.path == '/tab/list') {
        apiRequest.complete();
      }
    });

    Process? process;
    try {
      process = await Process.start(
        Platform.resolvedExecutable,
        ['run', 'bin/main.dart', '--host', '127.0.0.1', '--port', '${server.port}'],
      );
      final output = StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
      process.stderr.drain<void>();
      process.stdin.writeln(jsonEncode({
        'jsonrpc': '2.0',
        'id': 1,
        'method': 'initialize',
        'params': {
          'protocolVersion': '2025-03-26',
          'capabilities': {},
          'clientInfo': {'name': 'test', 'version': '1'},
        },
      }));
      await process.stdin.flush();
      expect(await output.moveNext().timeout(const Duration(seconds: 10)), isTrue);
      expect(jsonDecode(output.current)['result'], isNotNull);
      process.stdin.writeln(jsonEncode({
        'jsonrpc': '2.0',
        'method': 'notifications/initialized',
      }));
      process.stdin.writeln(jsonEncode({
        'jsonrpc': '2.0',
        'id': 2,
        'method': 'tools/call',
        'params': {'name': 'tab_list', 'arguments': {}},
      }));
      await process.stdin.flush();
      await apiRequest.future.timeout(const Duration(seconds: 10));
      await process.stdin.close();
      expect(await process.exitCode.timeout(const Duration(seconds: 8)), 0);
      await output.cancel();
    } finally {
      process?.kill();
      if (process != null) {
        await process.exitCode;
      }
      await server.close(force: true);
    }
  });
}
