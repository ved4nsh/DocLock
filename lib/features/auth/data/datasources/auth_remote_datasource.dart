import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';
import '../models/token_model.dart';

abstract class AuthRemoteDataSource {
  Future<TokenModel> login({required String email, required String password});
  Future<TokenModel> register({required String email, required String password});
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final http.Client _client;
  final String _baseUrl;

  AuthRemoteDataSourceImpl({
    http.Client? client,
    String? baseUrl,
  })  : _client = client ?? ApiClient.shared,
        _baseUrl = baseUrl ?? ApiConstants.baseUrl;

  @override
  Future<TokenModel> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$_baseUrl${ApiConstants.loginEndpoint}');

    try {
      final response = await _client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        return TokenModel.fromJson(responseData);
      }
      ApiClient.throwFromResponse(response, fallbackPrefix: 'Failed to authenticate');
    } on FormatException {
      throw Exception('Invalid server response format');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: Could not reach backend server at $_baseUrl');
    }
  }

  @override
  Future<TokenModel> register({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$_baseUrl${ApiConstants.registerEndpoint}');

    try {
      final response = await _client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = jsonDecode(response.body);
        return TokenModel.fromJson(responseData);
      }
      ApiClient.throwFromResponse(response, fallbackPrefix: 'Failed to create account');
    } on FormatException {
      throw Exception('Invalid server response format');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: Could not reach backend server at $_baseUrl');
    }
  }
}
