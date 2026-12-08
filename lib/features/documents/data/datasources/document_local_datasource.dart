import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/document_model.dart';

abstract class DocumentLocalDataSource {
  Future<void> cacheDocuments(List<DocumentModel> documents);
  Future<List<DocumentModel>> getCachedDocuments();
  Future<void> clearCache();
}

class DocumentLocalDataSourceImpl implements DocumentLocalDataSource {
  final FlutterSecureStorage _storage;

  DocumentLocalDataSourceImpl({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _cacheKey = 'doclock_cached_documents';

  @override
  Future<void> cacheDocuments(List<DocumentModel> documents) async {
    final encoded = jsonEncode(documents.map((d) => d.toJson()).toList());
    await _storage.write(key: _cacheKey, value: encoded);
  }

  @override
  Future<List<DocumentModel>> getCachedDocuments() async {
    final raw = await _storage.read(key: _cacheKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(DocumentModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> clearCache() async {
    await _storage.delete(key: _cacheKey);
  }
}
