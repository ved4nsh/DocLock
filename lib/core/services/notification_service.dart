import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import '../network/api_client.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (kDebugMode) {
    print('FCM Background message: ${message.messageId}');
  }
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  String? _currentToken;
  String? _authToken;
  bool _listenersRegistered = false;

  /// Initializes FCM, requests permissions, and uploads the token if authenticated.
  Future<void> init({String? authToken}) async {
    _authToken = authToken;

    // 1. Request notification permissions (required for Android 13+ & iOS)
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      // 2. Register handlers only once across the app lifecycle
      if (!_listenersRegistered) {
        _listenersRegistered = true;
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

        _fcm.onTokenRefresh.listen((newToken) {
          _currentToken = newToken;
          if (_authToken != null) {
            registerTokenWithBackend(_authToken!, newToken);
          }
        });

        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          if (kDebugMode) {
            print('FCM Foreground message received: ${message.notification?.title}');
          }
        });
      }

      // 3. Get device FCM token and send to backend
      try {
        _currentToken = await _fcm.getToken();
        if (_currentToken != null && _authToken != null) {
          await registerTokenWithBackend(_authToken!, _currentToken!);
        }
      } catch (e) {
        if (kDebugMode) print('Error obtaining FCM token: $e');
      }
    }
  }

  /// Registers/updates the FCM token on the backend via PUT /api/v1/notifications/fcm-token
  Future<bool> registerTokenWithBackend(String authToken, String fcmToken) async {
    _authToken = authToken;
    _currentToken = fcmToken;
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.fcmTokenEndpoint}');
      final response = await ApiClient.shared.put(
        url,
        headers: {
          'Authorization': 'Bearer $authToken',
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'fcm_token': fcmToken,
          'token': fcmToken, // supporting both key variants
        }),
      );
      if (kDebugMode) {
        print('FCM Token registered with backend: ${response.statusCode}');
      }
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      if (kDebugMode) print('Failed to send FCM token to backend: $e');
      return false;
    }
  }

  /// Removes the token on logout via DELETE /api/v1/notifications/fcm-token
  Future<bool> deleteTokenFromBackend(String authToken) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.fcmTokenEndpoint}');
      final response = await ApiClient.shared.delete(
        url,
        headers: {
          'Authorization': 'Bearer $authToken',
          'Accept': 'application/json',
        },
      );
      _authToken = null;
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      if (kDebugMode) print('Failed to delete FCM token on backend: $e');
      return false;
    }
  }

  /// Triggers a test push notification via POST /api/v1/notifications/test
  Future<bool> sendTestPush(String authToken) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.notificationTestEndpoint}');
      final response = await ApiClient.shared.post(
        url,
        headers: {
          'Authorization': 'Bearer $authToken',
          'Accept': 'application/json',
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) print('Failed to send test notification: $e');
      return false;
    }
  }
}

