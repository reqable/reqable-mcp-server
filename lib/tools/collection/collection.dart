import 'dart:convert';

import 'package:mcp_dart/mcp_dart.dart';
import 'package:reqable_mcp_server/api/client.dart';
import 'package:reqable_mcp_server/tools/rest/base.dart';
import 'package:reqable_mcp_server/tools/rest/grpc.dart';
import 'package:reqable_mcp_server/tools/rest/http.dart';
import 'package:reqable_mcp_server/tools/rest/raw.dart';
import 'package:reqable_mcp_server/tools/rest/websocket.dart';
import 'package:reqable_mcp_server/tools/result.dart';
import 'package:reqable_mcp_server/tools/schema.dart';
import 'package:reqable_mcp_server/tools/tool.dart';
import 'package:reqable_mcp_server/tools/validate.dart';

void registerCollectionTools(McpServer server, ReqableApiClient client, McpToolScope scope) {
	if (!scope.toolGroups.contains(McpToolGroup.collection)) {
		return;
	}
	final _RestCollectionService service = _RestCollectionService(
		client: client,
	);
	server.registerTool(
		'collection_list',
		title: 'List Collections',
		description: 'List all Reqable collection IDs.',
		annotations: ToolAnnotations(
			readOnlyHint: true,
		),
		outputSchema: ToolOutputSchema(
      title: 'Collection ID List',
      description: 'The collection IDs returned by Reqable.',
      properties: {
        'items': JsonArray(
          items: _kCollectionIdScheme,
        ),
      },
      required: ['items'],
    ),
		callback: (args, extra) {
			return buildContentResult(
				apiCall: service.listCollections,
				contentBuilder: (String result, dynamic structuredResult) {
					if (structuredResult.isEmpty) {
						return 'There is currently no collection.';
					}
					return result;
				},
			);
		},
	);
	server.registerTool(
		'collection_structure',
		title: 'Get Collection Structure',
		description: 'Get the collection tree structure for all Reqable collections. The structure doesn\'t include the detailed node data.',
		annotations: ToolAnnotations(
			readOnlyHint: true,
		),
		outputSchema: ToolOutputSchema(
      title: 'Collection Structure List',
      description: 'The collection tree structures returned by Reqable.',
      properties: {
        'items': JsonArray(
          items: _kCollectionStructureNodeSchema,
        ),
      },
      required: ['items'],
    ),
		callback: (args, extra) {
			return buildContentResult(
				apiCall: service.getStructure,
        contentBuilder: (String result, dynamic structuredResult) {
					if (structuredResult.isEmpty) {
						return 'There is currently no collection.';
					}
					return result;
				},
			);
		},
	);
  server.registerTool(
    'collection_api_search',
    title: 'Search Collection APIs',
    description:
        'Search saved Reqable collection APIs by name, URL, or method.',
    annotations: ToolAnnotations(
      readOnlyHint: true,
    ),
    inputSchema: const ToolInputSchema(
      description:
          'Provide a search query and optionally limit the search to one collection.',
      properties: {
        'query': JsonString(
          title: 'Search Query',
          description:
              'Case-insensitive text to find in an API name, URL, or method.',
        ),
        'collectionId': _kCollectionIdScheme,
      },
      required: ['query'],
    ),
    outputSchema: _kCollectionApiSearchSchema,
    callback: (args, extra) {
      final CallToolResult? queryValidationError =
          validateRequiredStringArgument(
        args,
        key: 'query',
      );
      if (queryValidationError != null) {
        return queryValidationError;
      }
      if (args.containsKey('collectionId')) {
        final CallToolResult? collectionIdValidationError =
            validateRequiredStringArgument(args, key: 'collectionId');
        if (collectionIdValidationError != null) {
          return collectionIdValidationError;
        }
      }
      return buildContentResult(
        apiCall: () => service.searchApis(args),
      );
    },
  );
	server.registerTool(
		'collection_get',
		title: 'Get Collection Properties',
		description: 'Get the properties of a Reqable collection by collection ID.',
		annotations: ToolAnnotations(
			readOnlyHint: true,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the collection ID to retrieve.',
			properties: {
				'id': _kCollectionIdScheme,
			},
			required: ['id'],
		),
		outputSchema: _kCollectionPropertiesSchema,
		callback: (args, extra) {
			final CallToolResult? validationError = validateRequiredStringArgument(
				args,
				key: 'id',
			);
			if (validationError != null) {
				return validationError;
			}
			return buildContentResult(
				apiCall: () => service.getCollection(args),
			);
		},
	);
	server.registerTool(
		'collection_create',
		title: 'Create Collection',
		description: 'Create a new Reqable collection by name.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: false,
			idempotentHint: false,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the new collection name.',
			properties: {
				'name': JsonString(
					title: 'Collection Name',
					description: 'The new collection name.',
				),
			},
			required: ['name'],
		),
		outputSchema: ToolOutputSchema(
      title: 'Collection Create ID',
      description: 'The collection ID returned by Reqable for the newly created collection.',
      properties: {
        'id': _kCollectionIdScheme,
      },
      required: ['id'],
    ),
		callback: (args, extra) {
			final CallToolResult? validationError = validateRequiredStringArgument(
				args,
				key: 'name',
			);
			if (validationError != null) {
				return validationError;
			}
			return buildContentResult(
				apiCall: () => service.createCollection(args),
			);
		},
	);
	server.registerTool(
		'collection_update',
		title: 'Update Collection Properties',
		description: 'Update a Reqable collection properties, including name, inherited query, inherited headers, inherited script, inherited authorization, and documentation.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: false,
			idempotentHint: false,
		),
		inputSchema: ToolInputSchema(
      description: 'The collection ID and collection properties payload.',
      properties: {
        'id': _kCollectionIdScheme,
        ..._kCollectionPropertiesSchema.properties ?? const {},
      },
      required: ['id'],
      additionalProperties: true,
    ),
		outputSchema: kMutationResultSchema,
		callback: (args, extra) {
			return buildVoidResult(
				apiCall: () => service.updateCollection(args),
				message: 'Successfully updated the collection properties.',
			);
		},
	);
	server.registerTool(
		'collection_delete',
		title: 'Delete Collection',
		description: 'Delete a Reqable collection by collection ID.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: true,
			idempotentHint: false,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the collection ID to delete.',
			properties: {
				'id': _kCollectionIdScheme,
			},
			required: ['id'],
		),
		outputSchema: kMutationResultSchema,
		callback: (args, extra) {
			final CallToolResult? validationError = validateRequiredStringArgument(
				args,
				key: 'id',
			);
			if (validationError != null) {
				return validationError;
			}
			return buildVoidResult(
				apiCall: () => service.deleteCollection(args),
				message: 'Successfully deleted the collection.',
			);
		},
	);
	server.registerTool(
		'collection_folder_get',
		title: 'Get Folder Properties',
		description: 'Get a Reqable collection folder properties object by collection ID and folder ID.',
		annotations: ToolAnnotations(
			readOnlyHint: true,
		),
		inputSchema: _kCollectionFolderIdentitySchema,
		outputSchema: _kFolderPropertiesSchema,
		callback: (args, extra) {
			final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
        args,
        key: 'collectionId',
      );
      if (collectionIdValidationError != null) {
        return collectionIdValidationError;
      }
      final CallToolResult? idValidationError = validateRequiredStringArgument(
        args,
        key: 'id',
      );
      if (idValidationError != null) {
        return idValidationError;
      }
			return buildContentResult(
				apiCall: () => service.getFolder(args),
			);
		},
	);
	server.registerTool(
		'collection_folder_create',
		title: 'Create Folder',
		description: 'Create a new folder in a Reqable collection, optionally under a parent folder.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: false,
			idempotentHint: false,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the collection ID, new folder name, and optional parent folder ID.',
			properties: {
				'collectionId': _kCollectionIdScheme,
				'name': JsonString(
					title: 'Folder Name',
					description: 'The new folder name.',
				),
				'parentId': JsonString(
					title: 'Parent Folder ID',
					description: 'Optional parent folder ID.',
				),
			},
			required: ['collectionId', 'name'],
		),
		outputSchema: ToolOutputSchema(
			title: 'Folder Create Result',
			description: 'The folder ID returned by Reqable for the newly created folder.',
			properties: {
				'id': _kFolderIdScheme,
			},
			required: ['id'],
		),
		callback: (args, extra) {
			final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
				args,
				key: 'collectionId',
			);
			if (collectionIdValidationError != null) {
				return collectionIdValidationError;
			}
			final CallToolResult? nameValidationError = validateRequiredStringArgument(
				args,
				key: 'name',
			);
			if (nameValidationError != null) {
				return nameValidationError;
			}
			return buildContentResult(
				apiCall: () => service.createFolder(args),
			);
		},
	);
  if (scope == McpToolScope.all) {
    server.registerTool(
      'collection_folder_update',
      title: 'Update Folder Properties',
      description: 'Update a Reqable collection folder properties object.',
      annotations: ToolAnnotations(
        readOnlyHint: false,
        destructiveHint: false,
        idempotentHint: false,
      ),
      inputSchema: ToolInputSchema(
        description: 'The collection ID, folder ID, and folder properties payload.',
        properties: {
          'collectionId': JsonString(
            title: 'Collection ID',
            description: 'The containing collection ID.',
          ),
          'id': JsonString(
            title: 'Folder ID',
            description: 'The folder ID.',
          ),
          ..._kFolderPropertiesSchema.properties ?? const {},
        },
        required: ['collectionId', 'id'],
        additionalProperties: true,
      ),
      outputSchema: kMutationResultSchema,
      callback: (args, extra) {
        final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
          args,
          key: 'collectionId',
        );
        if (collectionIdValidationError != null) {
          return collectionIdValidationError;
        }
        final CallToolResult? idValidationError = validateRequiredStringArgument(
          args,
          key: 'id',
        );
        if (idValidationError != null) {
          return idValidationError;
        }
        return buildVoidResult(
          apiCall: () => service.updateFolder(args),
          message: 'Successfully updated the folder properties.',
        );
      },
    );
  }
  if (scope == McpToolScope.all) {
    server.registerTool(
      'collection_folder_delete',
      title: 'Delete Folder',
      description: 'Delete a folder from a Reqable collection.',
      annotations: ToolAnnotations(
        readOnlyHint: false,
        destructiveHint: true,
        idempotentHint: false,
      ),
      inputSchema: _kCollectionFolderIdentitySchema,
      outputSchema: kMutationResultSchema,
      callback: (args, extra) {
        final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
          args,
          key: 'collectionId',
        );
        if (collectionIdValidationError != null) {
          return collectionIdValidationError;
        }
        final CallToolResult? idValidationError = validateRequiredStringArgument(
          args,
          key: 'id',
        );
        if (idValidationError != null) {
          return idValidationError;
        }
        return buildVoidResult(
          apiCall: () => service.deleteFolder(args),
          message: 'Successfully deleted the folder.',
        );
      },
    );
  }
	server.registerTool(
		'collection_api_get',
		title: 'Get Http or WebSocket in Collection By ID',
		description: 'Get a Reqable HTTP or WebSocket API details in a collection by collection ID and API ID.',
		annotations: ToolAnnotations(
			readOnlyHint: true,
		),
		inputSchema: ToolInputSchema(
      description: 'The collection ID and API ID.',
      properties: {
        'collectionId': _kCollectionIdScheme,
        'id': _kApiIdScheme,
      },
      required: ['collectionId', 'id'],
    ),
    outputSchema: ToolOutputSchema(
      title: 'API Details',
      description: 'The HTTP or WebSocket API details returned by Reqable.',
      properties: {
        'api': kCollectionApiSchema,
      },
      required: ['api'],
    ),
		callback: (args, extra) {
			final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
        args,
        key: 'collectionId',
      );
      if (collectionIdValidationError != null) {
        return collectionIdValidationError;
      }
      final CallToolResult? idValidationError = validateRequiredStringArgument(
        args,
        key: 'id',
      );
      if (idValidationError != null) {
        return idValidationError;
      }
			return buildContentResult(
				apiCall: () => service.getApi(args),
			);
		},
	);
	server.registerTool(
		'collection_api_create',
		title: 'Create API into Collection From cURL',
		description: 'Create a new API in a Reqable collection from a cURL command.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: false,
			idempotentHint: false,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the collection ID, a cURL command, and an optional parent folder ID.',
			properties: {
				'collectionId': _kCollectionIdScheme,
				'parentId': _kFolderIdScheme,
				'curl': JsonString(
					title: 'cURL Command',
					description: 'The cURL command used to create the HTTP API.',
				),
			},
			required: ['collectionId', 'curl'],
		),
    outputSchema: ToolOutputSchema(
      title: 'API Details',
      description: 'The HTTP or WebSocket API details returned by Reqable.',
      properties: {
        'api': kCollectionApiSchema,
      },
      required: ['api'],
    ),
		callback: (args, extra) {
			final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
				args,
				key: 'collectionId',
			);
			if (collectionIdValidationError != null) {
				return collectionIdValidationError;
			}
			final CallToolResult? curlError = validateRequiredStringArgument(
				args,
				key: 'curl',
			);
			if (curlError != null) {
				return curlError;
			}
			return buildContentResult(
				apiCall: () => service.createApi(args),
			);
		},
	);
	server.registerTool(
		'collection_api_add',
		title: 'Add HTTP or WebSocket API into Collection',
		description: 'Add a created HTTP or WebSocket API into a Reqable collection.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: false,
			idempotentHint: false,
		),
		inputSchema: ToolInputSchema(
      description: 'The collection ID and the HTTP or WebSocket API payload.',
      properties: {
        'collectionId': _kCollectionIdScheme,
        'parentId': JsonString(
					title: 'Parent Folder ID',
					description: 'Optional parent folder ID.',
				),
        'api': kCollectionApiWithoutIdSchema,
      },
      required: ['collectionId', 'api'],
    ),
    outputSchema: ToolOutputSchema(
      title: 'API Details',
      description: 'The HTTP or WebSocket API details returned by Reqable.',
      properties: {
        'api': kCollectionApiSchema,
      },
      required: ['api'],
    ),
		callback: (args, extra) {
      final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
				args,
				key: 'collectionId',
			);
			if (collectionIdValidationError != null) {
				return collectionIdValidationError;
			}
      final CallToolResult? apiValidationError = validateRequiredObjectArgument(
        args,
        key: 'api',
      );
			if (apiValidationError != null) {
				return apiValidationError;
			}
			return buildContentResult(
				apiCall: () => service.addApi(args),
			);
		},
	);
	server.registerTool(
		'collection_api_update',
		title: 'Update API in Collection',
		description: 'Update an existing HTTP or WebSocket API in a Reqable collection.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: false,
			idempotentHint: false,
		),
		inputSchema: ToolInputSchema(
      description: 'The collection ID and the HTTP or WebSocket API payload.',
      properties: {
        'collectionId': _kCollectionIdScheme,
        'api': kCollectionApiSchema,
      },
      required: ['collectionId', 'api'],
    ),
		outputSchema: kMutationResultSchema,
		callback: (args, extra) {
      final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
				args,
				key: 'collectionId',
			);
			if (collectionIdValidationError != null) {
				return collectionIdValidationError;
			}
      final CallToolResult? apiValidationError = validateRequiredObjectArgument(
        args,
        key: 'api',
      );
			if (apiValidationError != null) {
				return apiValidationError;
			}
			return buildVoidResult(
				apiCall: () => service.updateApi(args),
				message: 'Successfully updated the API.',
			);
		},
	);
	server.registerTool(
		'collection_api_delete',
		title: 'Delete HTTP or WebSocket API from Collection',
		description: 'Delete a HTTP or WebSocket API from a Reqable collection by collection ID and API ID.',
		annotations: ToolAnnotations(
			readOnlyHint: false,
			destructiveHint: true,
			idempotentHint: false,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the collection ID and the API ID to delete.',
			properties: {
				'collectionId': _kCollectionIdScheme,
				'id': _kApiIdScheme,
			},
			required: ['collectionId', 'id'],
		),
		outputSchema: kMutationResultSchema,
		callback: (args, extra) {
			final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
        args,
        key: 'collectionId',
      );
      if (collectionIdValidationError != null) {
        return collectionIdValidationError;
      }
      final CallToolResult? idValidationError = validateRequiredStringArgument(
        args,
        key: 'id',
      );
      if (idValidationError != null) {
        return idValidationError;
      }
			return buildVoidResult(
				apiCall: () => service.deleteApi(args),
				message: 'Successfully deleted the API from the collection.',
			);
		},
	);
  server.registerTool(
		'collection_api_generate_curl',
		title: 'Generate cURL Command for HTTP API',
		description: 'Generate a cURL command for a HTTP API in a Reqable collection by collection ID and API ID.',
		annotations: ToolAnnotations(
			readOnlyHint: true,
		),
		inputSchema: const ToolInputSchema(
			description: 'Provide the collection ID and the HTTP API ID to generate a cURL command.',
			properties: {
				'collectionId': _kCollectionIdScheme,
				'id': JsonString(
          title: 'HTTP API ID',
          description: 'The Reqable unique HTTP API identifier.',
        )
			},
			required: ['collectionId', 'id'],
		),
		callback: (args, extra) {
			final CallToolResult? collectionIdValidationError = validateRequiredStringArgument(
        args,
        key: 'collectionId',
      );
      if (collectionIdValidationError != null) {
        return collectionIdValidationError;
      }
      final CallToolResult? idValidationError = validateRequiredStringArgument(
        args,
        key: 'id',
      );
      if (idValidationError != null) {
        return idValidationError;
      }
			return buildTextResult(
				apiCall: () => service.generateCurlCommand(args),
			);
		},
	);
}

class _RestCollectionService {

	final ReqableApiClient client;

	const _RestCollectionService({
		required this.client,
	});

	Future<String> listCollections() {
		return client.sendGetRequest(
			const VoidRequest(route: '/collection/list'),
		);
	}

	Future<String> getStructure() {
		return client.sendGetRequest(
			const VoidRequest(route: '/collection/structure'),
		);
	}

  Future<String> searchApis(Map<String, dynamic> args) async {
    final String query = (args['query'] as String).toLowerCase();
    final String? requestedCollectionId = args['collectionId'] as String?;
    final dynamic decoded = jsonDecode(await getStructure());
    final List<dynamic> roots = _structureItems(decoded);
    final _CollectionSearchState state = _CollectionSearchState();

    for (final dynamic root in roots) {
      if (root is! Map) {
        continue;
      }
      if (!state.budget.take()) {
        state.truncated = true;
        break;
      }
      final String? collectionId = _stringValue(root['id']);
      if (collectionId == null ||
          (requestedCollectionId != null &&
              collectionId != requestedCollectionId)) {
        continue;
      }
      await _searchNode(
        root,
        collectionId: collectionId,
        path: <String>[_stringValue(root['name']) ?? collectionId],
        query: query,
        state: state,
      );
      if (state.truncated) {
        break;
      }
    }
    return jsonEncode(<String, dynamic>{
      'items': state.matches,
      'truncated': state.truncated,
    });
  }

  static const int _kCollectionApiSearchLimit = 50;
  static const int _kCollectionSearchRequestBudget = 200;

  Future<void> _searchNode(
    Map node, {
    required String collectionId,
    required List<String> path,
    required String query,
    required _CollectionSearchState state,
  }) async {
    if (state.truncated) {
      return;
    }
    final String? type = _stringValue(node['type']);
    final String? id = _stringValue(node['id']);
    if ((type == 'api' || type == 'websocket') && id != null) {
      if (!state.budget.take()) {
        state.truncated = true;
        return;
      }
      final Map<String, dynamic>? api = await _getSearchApi(
        collectionId: collectionId,
        id: id,
      );
      final String name =
          _stringValue(api?['name']) ?? _stringValue(node['name']) ?? id;
      final String? url = _searchUrl(api?['url']);
      final String? method =
          _searchMethod(api?['method']) ?? _stringValue(node['method']);
      final String searchable = <String>[
        name,
        if (url != null) url,
        if (method != null) method,
      ].join(' ').toLowerCase();
      if (searchable.contains(query)) {
        final Map<String, dynamic> result = <String, dynamic>{
          'path': path.join('/'),
          'id': id,
          'name': name,
          'url': url ?? '',
        };
        if (method != null) {
          result['method'] = method;
        }
        state.matches.add(result);
        if (state.matches.length >= _kCollectionApiSearchLimit) {
          state.truncated = true;
        }
      }
      return;
    }
    if (type != 'collection' && type != 'folder') {
      return;
    }
    final dynamic children = node['items'] ?? node['children'];
    if (children is! List) {
      return;
    }
    for (final dynamic child in children) {
      if (child is! Map) {
        continue;
      }
      if (!state.budget.take()) {
        state.truncated = true;
        return;
      }
      final String childType = _stringValue(child['type']) ?? '';
      final List<String> childPath = childType == 'folder'
          ? <String>[...path, _stringValue(child['name']) ?? '']
          : path;
      await _searchNode(
        child,
        collectionId: collectionId,
        path: childPath,
        query: query,
        state: state,
      );
      if (state.truncated) {
        return;
      }
    }
  }

  Future<Map<String, dynamic>?> _getSearchApi({
    required String collectionId,
    required String id,
  }) async {
    final dynamic decoded = jsonDecode(await getApi(<String, dynamic>{
      'collectionId': collectionId,
      'id': id,
    }));
    if (decoded is Map && decoded['api'] is Map) {
      return Map<String, dynamic>.from(decoded['api'] as Map);
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    return null;
  }

  static List<dynamic> _structureItems(dynamic decoded) {
    if (decoded is List) {
      return decoded;
    }
    if (decoded is Map && decoded['items'] is List) {
      return decoded['items'] as List<dynamic>;
    }
    return const <dynamic>[];
  }

  static String? _stringValue(dynamic value) {
    return value is String && value.isNotEmpty ? value : null;
  }

  static String? _searchUrl(dynamic value) {
    if (value is String) {
      return value;
    }
    if (value is Map) {
      final String? base = _stringValue(value['base']);
      if (base == null) {
        return null;
      }
      final dynamic query = value['query'];
      final List<String> queryParts = <String>[];
      if (query is List) {
        for (final dynamic entry in query) {
          if (entry is! Map || entry['disabled'] == true) {
            continue;
          }
          final String? key = _stringValue(entry['key']);
          final String? entryValue = _stringValue(entry['value']);
          if (key != null) {
            queryParts.add(
              entryValue == null ? key : '$key=$entryValue',
            );
          }
        }
      }
      final StringBuffer url = StringBuffer(base);
      if (queryParts.isNotEmpty) {
        url
          ..write(base.contains('?') ? '&' : '?')
          ..write(queryParts.join('&'));
      }
      final String? fragment = _stringValue(value['fragment']);
      if (fragment != null) {
        url
          ..write('#')
          ..write(fragment);
      }
      return url.toString();
    }
    return null;
  }

  static String? _searchMethod(dynamic value) {
    if (value is String) {
      return value;
    }
    if (value is Map) {
      return _stringValue(value['name']);
    }
    return null;
  }

	Future<String> getCollection(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/get', jsonMap: args),
		);
	}

	Future<String> createCollection(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/create', jsonMap: {
				'name': args['name'],
			}),
		);
	}

	Future<void> updateCollection(Map<String, dynamic> args) async {
		await client.sendPostRequest(
			JsonRequest(route: '/collection/update', jsonMap: args),
		);
	}

	Future<void> deleteCollection(Map<String, dynamic> args) async {
		await client.sendPostRequest(
			JsonRequest(route: '/collection/delete', jsonMap: args),
		);
	}

	Future<String> getFolder(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/folder/get', jsonMap: args),
		);
	}

	Future<String> createFolder(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/folder/create', jsonMap: args),
		);
	}

	Future<void> updateFolder(Map<String, dynamic> args) async {
		await client.sendPostRequest(
			JsonRequest(route: '/collection/folder/update', jsonMap: args),
		);
	}

	Future<void> deleteFolder(Map<String, dynamic> args) async {
		await client.sendPostRequest(
			JsonRequest(route: '/collection/folder/delete', jsonMap: args),
		);
	}

	Future<String> getApi(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/api/get', jsonMap: args),
		);
	}

	Future<String> createApi(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/api/create', jsonMap: args),
		);
	}

	Future<String> addApi(Map<String, dynamic> args) {
		return client.sendPostRequest(
			JsonRequest(route: '/collection/api/add', jsonMap: args),
		);
	}

	Future<void> updateApi(Map<String, dynamic> args) async {
		await client.sendPostRequest(
			JsonRequest(route: '/collection/api/update', jsonMap: args),
		);
	}

	Future<void> deleteApi(Map<String, dynamic> args) async {
		await client.sendPostRequest(
			JsonRequest(route: '/collection/api/delete', jsonMap: args),
		);
	}

  Future<String> generateCurlCommand(Map<String, dynamic> args) {
    return client.sendPostRequest(
      JsonRequest(route: '/collection/api/generate/curl', jsonMap: args),
    );
  }

}

class _CollectionSearchState {
  final _CollectionSearchBudget budget = _CollectionSearchBudget(
    _RestCollectionService._kCollectionSearchRequestBudget,
  );
  final List<Map<String, dynamic>> matches = <Map<String, dynamic>>[];
  bool truncated = false;
}

class _CollectionSearchBudget {
  int remaining;

  _CollectionSearchBudget(this.remaining);

  bool take() {
    if (remaining == 0) {
      return false;
    }
    remaining--;
    return true;
  }
}

const JsonString _kCollectionIdScheme = JsonString(
  title: 'Collection ID',
  description: 'The Reqable unique collection identifier.',
);

const JsonString _kFolderIdScheme = JsonString(
  title: 'Folder ID',
  description: 'The Reqable unique collection folder identifier.',
);

const JsonString _kApiIdScheme = JsonString(
  title: 'API ID',
  description: 'The Reqable unique HTTP/WebSocket API identifier.',
);

const JsonObject _kCollectionStructureNodeSchema = JsonObject(
	title: 'Collection Structure Node',
	description: 'A collection, folder, or HTTP/WebSocket node in the collection tree.',
	properties: {
		'id': JsonString(
			title: 'ID',
			description: 'The node identifier.',
		),
		'name': JsonString(
			title: 'Name',
			description: 'The node name.',
		),
		'type': JsonString(
			title: 'Type',
			description: 'The node type.',
			enumValues: ['collection', 'folder', 'api', 'websocket'],
		),
		'items': JsonArray(
			title: 'Children',
			description: 'The child nodes for collection and folder nodes.',
			items: JsonObject(
				additionalProperties: true,
			),
		),
	},
	required: ['id', 'name', 'type'],
	additionalProperties: true,
);

const JsonObject _kCollectionApiSearchResultSchema = JsonObject(
  title: 'Collection API Search Result',
  description:
      'A bounded collection API search result containing request metadata only.',
  properties: {
    'path': JsonString(
      title: 'Collection Path',
      description: 'The collection and folder path containing the API.',
    ),
    'id': _kApiIdScheme,
    'name': JsonString(
      title: 'API Name',
      description: 'The saved API name.',
    ),
    'url': JsonString(
      title: 'URL',
      description: 'The saved API URL.',
    ),
    'method': JsonString(
      title: 'Method',
      description: 'The saved request method, when available.',
    ),
  },
  required: ['path', 'id', 'name', 'url'],
  additionalProperties: false,
);

const JsonObject _kCollectionApiSearchSchema = ToolOutputSchema(
  title: 'Collection API Search Results',
  description: 'Bounded saved collection APIs matching the query.',
  properties: {
    'items': JsonArray(
      items: _kCollectionApiSearchResultSchema,
    ),
    'truncated': JsonBoolean(
      title: 'Truncated',
      description: 'Whether the result reached the result or request budget.',
    ),
  },
  required: ['items', 'truncated'],
);

const JsonObject _kCollectionFolderIdentitySchema = ToolInputSchema(
	title: 'Collection Folder Identifier',
	description: 'The collection ID and folder ID.',
	properties: {
		'collectionId': _kCollectionIdScheme,
		'id': _kFolderIdScheme,
	},
	required: ['collectionId', 'id'],
);

final JsonObject _kCollectionPropertiesSchema = ToolOutputSchema(
	title: 'Collection Properties',
	description: 'The properties of a Reqable collection.',
	properties: {
		'name': JsonString(
      title: 'Name',
      description: 'The collection name.',
    ),
    'query': JsonArray(
      title: 'Inherited Query Entries',
      description: 'Collection-level inherited query parameters.',
      items: kSelectableStringEntrySchema,
    ),
    'headers': JsonArray(
      title: 'Inherited Headers',
      description: 'Collection-level inherited headers.',
      items: kSelectableStringEntrySchema,
    ),
    'script': JsonObject(
      title: 'Inherited Script',
      description: 'Collection-level inherited script.',
      properties: kRestHttpScriptSchema.properties,
      required: kRestHttpScriptSchema.required,
    ),
    'authorization': JsonOneOf(
      kRestRequestAuthorizationSchema.schemas,
      title: 'Inherited Authorization',
      description: 'Collection-level inherited authorization.',
    ),
    'documentation': kRestDocumentationSchema,
	},
	required: ['name'],
	additionalProperties: true,
);

final JsonObject _kFolderPropertiesSchema = ToolOutputSchema(
	title: 'Folder Properties',
	description: 'The properties of a Reqable collection folder.',
	properties: {
		'name': JsonString(
			title: 'Name',
			description: 'The folder name.',
		),
		'query': JsonArray(
			title: 'Inherited Query Entries',
			description: 'Folder-level inherited query parameters.',
			items: kSelectableStringEntrySchema,
		),
		'headers': JsonArray(
			title: 'Inherited Headers',
			description: 'Folder-level inherited headers.',
			items: kSelectableStringEntrySchema,
		),
		'script': JsonObject(
      title: 'Inherited Script',
      description: 'Folder-level inherited script.',
      properties: kRestHttpScriptSchema.properties,
      required: kRestHttpScriptSchema.required,
    ),
    'authorization': JsonOneOf(
      kRestRequestAuthorizationSchema.schemas,
      title: 'Inherited Authorization',
      description: 'Folder-level inherited authorization.',
    ),
		'documentation': kRestDocumentationSchema,
	},
	required: ['name'],
	additionalProperties: true,
);

const JsonSchema kCollectionApiSchema = JsonOneOf(
  [
    kRestHttpSchema,
    kRestWebSocketSchema,
    kRestRawSchema,
    kRestGrpcSchema,
  ],
  title: 'Collection API',
  description: 'A Reqable HTTP or WebSocket API in a collection.',
);

const JsonSchema kCollectionApiWithoutIdSchema = JsonOneOf(
  [
    kRestHttpWithoutIdSchema,
    kRestWebSocketWithoutIdSchema,
    kRestRawWithoutIdSchema,
    kRestGrpcWithoutIdSchema,
  ],
  title: 'Collection API',
  description: 'A Reqable HTTP or WebSocket API used to add into a collection.',
);