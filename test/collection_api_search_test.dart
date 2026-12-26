import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('searches names and reconstructed URLs through nested folders',
      () async {
    final harness = await _SearchHarness.start();
    try {
      final byUrl = await harness.call({'query': 'NEEDLE=YES'});
      expect(byUrl['items'], hasLength(1));
      expect(byUrl['items'][0]['id'], 'api-1');
      expect(byUrl['items'][0]['url'],
          'https://example.test/path?needle=yes#fragment');
      expect(byUrl['items'][0]['path'], 'Saved/Nested');

      final byName = await harness.call({'query': 'second api'});
      expect(byName['items'], hasLength(1));
      expect(byName['items'][0]['id'], 'api-2');

      final noMatch = await harness.call({'query': 'not-present'});
      expect(noMatch['items'], isEmpty);
      expect(noMatch['truncated'], isFalse);
    } finally {
      await harness.close();
    }
  });

  test('rejects an invalid query without calling Reqable', () async {
    final harness = await _SearchHarness.start();
    try {
      final result = await harness.call(const {});
      expect(result['error'], isNotNull);
      expect(harness.apiCalls, 0);
      expect(harness.structureCalls, 0);
    } finally {
      await harness.close();
    }
  });

  test('bounds collection traversal and API detail requests', () async {
    final harness = await _SearchHarness.start(budgetFixture: true);
    try {
      final result = await harness.call({'query': 'never-matches'});
      expect(result['truncated'], isTrue);
      expect(result['items'], isEmpty);
      expect(harness.apiCalls, lessThanOrEqualTo(200));
    } finally {
      await harness.close();
    }
  });
}

class _SearchHarness {
  final HttpServer apiServer;
  final Process process;
  final StreamIterator<String> output;
  int structureCalls = 0;
  int apiCalls = 0;
  final bool budgetFixture;

  _SearchHarness._({
    required this.apiServer,
    required this.process,
    required this.output,
    required this.budgetFixture,
  });

  static Future<_SearchHarness> start({bool budgetFixture = false}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    late final _SearchHarness harness;
    server.listen((request) async {
      if (request.uri.path == '/mcp/command') {
        request.response.statusCode = HttpStatus.serviceUnavailable;
        await request.response.close();
        return;
      }
      if (request.uri.path == '/collection/structure') {
        harness.structureCalls++;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(
            budgetFixture ? _budgetStructure() : _nestedStructure()));
        await request.response.close();
        return;
      }
      if (request.uri.path == '/collection/api/get') {
        harness.apiCalls++;
        final body = jsonDecode(await utf8.decoder.bind(request).join());
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({
          'api': budgetFixture
              ? {
                  'id': body['id'],
                  'name': 'Unused',
                  'url': 'https://unused.test'
                }
              : _apiDetails(body['id']),
        }));
        await request.response.close();
        return;
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });

    final process = await Process.start(
      Platform.resolvedExecutable,
      [
        'run',
        'bin/main.dart',
        '--host',
        '127.0.0.1',
        '--port',
        '${server.port}'
      ],
    );
    process.stderr.drain<void>();
    final output = StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()));
    harness = _SearchHarness._(
      apiServer: server,
      process: process,
      output: output,
      budgetFixture: budgetFixture,
    );
    await harness._initialize();
    return harness;
  }

  Future<void> _initialize() async {
    process.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'initialize',
      'params': {
        'protocolVersion': '2025-03-26',
        'capabilities': {},
        'clientInfo': {'name': 'collection-search-test', 'version': '1'},
      },
    }));
    await process.stdin.flush();
    await _nextResponse();
    process.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'method': 'notifications/initialized',
    }));
    await process.stdin.flush();
  }

  Future<Map<String, dynamic>> call(Map<String, dynamic> arguments) async {
    process.stdin.writeln(jsonEncode({
      'jsonrpc': '2.0',
      'id': 2,
      'method': 'tools/call',
      'params': {'name': 'collection_api_search', 'arguments': arguments},
    }));
    await process.stdin.flush();
    return _nextResponse();
  }

  Future<Map<String, dynamic>> _nextResponse() async {
    expect(
        await output.moveNext().timeout(const Duration(seconds: 10)), isTrue);
    final response = jsonDecode(output.current) as Map<String, dynamic>;
    final result = response['result'];
    if (result is Map<String, dynamic> &&
        result.containsKey('structuredContent')) {
      return Map<String, dynamic>.from(result['structuredContent'] as Map);
    }
    return response;
  }

  Future<void> close() async {
    await process.stdin.close();
    await process.exitCode.timeout(const Duration(seconds: 10));
    await output.cancel();
    await apiServer.close(force: true);
  }
}

List<Map<String, dynamic>> _nestedStructure() => [
      {
        'id': 'collection-1',
        'name': 'Saved',
        'type': 'collection',
        'items': [
          {
            'id': 'folder-1',
            'name': 'Nested',
            'type': 'folder',
            'items': [
              {'id': 'api-1', 'name': 'First', 'type': 'api'},
              {'id': 'api-2', 'name': 'Second', 'type': 'api'},
            ],
          },
        ],
      },
    ];

List<Map<String, dynamic>> _budgetStructure() => [
      {
        'id': 'collection-1',
        'name': 'Large',
        'type': 'collection',
        'items': List<Map<String, dynamic>>.generate(
            250,
            (index) => {
                  'id': 'api-$index',
                  'name': 'API $index',
                  'type': 'api',
                }),
      },
    ];

Map<String, dynamic> _apiDetails(dynamic id) {
  if (id == 'api-1') {
    return {
      'id': id,
      'name': 'First',
      'method': 'GET',
      'url': {
        'base': 'https://example.test/path',
        'query': [
          {'key': 'needle', 'value': 'yes'},
          {'key': 'disabled', 'value': 'ignored', 'disabled': true},
        ],
        'fragment': 'fragment',
      },
    };
  }
  return {
    'id': id,
    'name': 'Second API',
    'method': 'POST',
    'url': {'base': 'https://other.test/path'},
  };
}
