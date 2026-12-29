import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';


// Represents user-friendly API errors.
class ApiException implements Exception {
  final String message;

  ApiException(this.message);

  @override
  String toString() => message;
}

class ApiService {
  static const String _serverUnavailableMessage =
      'تعذر الاتصال بالخادم. تحقق من تشغيله واتصالك بالإنترنت ثم حاول مرة أخرى.';

  static Future<T> _withNetworkErrorHandling<T>(
    Future<T> Function() request,
  ) async {
    try {
      return await request();
    } on SocketException {
      throw ApiException(_serverUnavailableMessage);
    } on TimeoutException {
      throw ApiException('استغرق الاتصال وقتاً طويلاً. يرجى المحاولة مرة أخرى.');
    } on http.ClientException {
      throw ApiException(_serverUnavailableMessage);
    }
  }

  // Override for a device or emulator with:
  // flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const FlutterSecureStorage storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  // --------------------------------------------------
  // CHECK EMAIL / PHONE
  // --------------------------------------------------

  static Future<Map<String, dynamic>> checkIdentifier(String identifier) async {
    final response = await _withNetworkErrorHandling(
      () => http.post(
        Uri.parse('$baseUrl/api/auth/check-identifier/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'identifier': identifier}),
      ),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data;
    }

    throw Exception(data['detail'] ?? data['identifier'] ?? 'Request failed');
  }

  // --------------------------------------------------
  // SEND OTP
  // --------------------------------------------------

  static Future<Map<String, dynamic>> sendOtp({
    required String identifier,
    required String purpose,
  }) async {
    final response = await _withNetworkErrorHandling(
      () => http.post(
        Uri.parse('$baseUrl/api/auth/send-otp/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'identifier': identifier, 'purpose': purpose}),
      ),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data;
    }

    throw Exception(
      data['detail'] ?? data['identifier'] ?? 'Failed to send OTP',
    );
  }

  // --------------------------------------------------
  // VERIFY OTP
  // --------------------------------------------------

  static Future<Map<String, dynamic>> verifyOtp({
    required String identifier,
    required String otp,
    required String purpose,
  }) async {
    final response = await _withNetworkErrorHandling(
      () => http.post(
        Uri.parse('$baseUrl/api/auth/verify-otp/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'identifier': identifier,
          'otp': otp,
          'purpose': purpose,
        }),
      ),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data;
    }

    throw Exception(
      data['detail'] ?? data['identifier'] ?? 'OTP verification failed',
    );
  }

  // --------------------------------------------------
  // LOGIN WITH OTP
  // --------------------------------------------------

  static Future<Map<String, dynamic>> loginWithOtp({
    required String identifier,
    required String otp,
  }) async {
    final data = await verifyOtp(
      identifier: identifier,
      otp: otp,
      purpose: 'login',
    );

    await _saveTokens(data);

    return data;
  }

  // --------------------------------------------------
  // PASSWORD LOGIN
  // --------------------------------------------------

  static Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final response = await _withNetworkErrorHandling(
      () => http.post(
        Uri.parse('$baseUrl/api/auth/login/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'identifier': identifier, 'password': password}),
      ),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      await _saveTokens(data);
      return data;
    }

    throw Exception(data['detail'] ?? 'Login failed');
  }

  // --------------------------------------------------
  // REGISTER
  // --------------------------------------------------

  static Future<Map<String, dynamic>> register({
    required String registrationToken,
    required String fullName,
    String? dateOfBirth,
    required String password,
    required String confirmPassword,
    required bool acceptedTerms,
    required bool acceptedOffers,
    String? email,
    String? phoneNumber,
    String? avatarPath,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/auth/register/'),
    );

    request.fields['registration_token'] = registrationToken;

    request.fields['fullName'] = fullName;

    if (dateOfBirth != null) {
      request.fields['dateOfBirth'] = dateOfBirth;
    }

    request.fields['password'] = password;

    request.fields['confirmPassword'] = confirmPassword;

    request.fields['acceptedTerms'] = acceptedTerms.toString();

    request.fields['acceptedOffers'] = acceptedOffers.toString();

    if (email != null && email.isNotEmpty) {
      request.fields['email'] = email;
    }

    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      request.fields['phoneNumber'] = phoneNumber;
    }

    if (avatarPath != null && avatarPath.isNotEmpty) {
      request.files.add(
        await http.MultipartFile.fromPath('avatar', avatarPath),
      );
    }

    final streamedResponse = await _withNetworkErrorHandling(request.send);

    final response = await http.Response.fromStream(streamedResponse);

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      await _saveTokens(data);
      return data;
    }

    throw Exception(data['detail'] ?? data.toString());
  }


  // Creates a new conversation for the authenticated user.
  static Future<Map<String, dynamic>> createConversation({
    String title = 'New Chat',
  }) async {
    // Get the stored access token.
    var token = await getAccessToken();

    // Send a request to create a new conversation.
    Future<http.Response> send(String? accessToken) async {
      return _withNetworkErrorHandling(
        () => http.post(
          Uri.parse('$baseUrl/api/learning/conversations/'),
          headers: {
            'Content-Type': 'application/json',
            if (accessToken != null && accessToken.isNotEmpty)
              'Authorization': 'Bearer $accessToken',
          },
          body: jsonEncode({
            'title': title,
          }),
        ),
      );
    }

    // Send the initial request.
    var response = await send(token);

    // Refresh the access token and retry if it has expired.
    if (response.statusCode == 401 &&
        token != null &&
        token.isNotEmpty &&
        await refreshAccessToken()) {
      token = await getAccessToken();
      response = await send(token);
    }

    // Decode the response returned by Django.
    final data = jsonDecode(response.body) as Map<String, dynamic>;

    // Return the created conversation if successful.
    if (response.statusCode == 201) {
      return data;
    }

    // Throw an exception if the request failed.
    throw Exception(
      data['message'] ??
          data['detail'] ??
          'Failed to create conversation.',
    );
  }


    // Retrieves all conversations belonging to the authenticated user.
  static Future<List<dynamic>> getConversations() async {
    // Get the stored access token.
    var token = await getAccessToken();

    // Send a request to retrieve conversations.
    Future<http.Response> send(String? accessToken) async {
      return _withNetworkErrorHandling(
        () => http.get(
          Uri.parse('$baseUrl/api/learning/conversations/'),
          headers: {
            'Content-Type': 'application/json',
            if (accessToken != null && accessToken.isNotEmpty)
              'Authorization': 'Bearer $accessToken',
          },
        ),
      );
    }

    // Send the initial request.
    var response = await send(token);

    // Refresh the token and retry if authentication has expired.
    if (response.statusCode == 401 &&
        token != null &&
        token.isNotEmpty &&
        await refreshAccessToken()) {
      token = await getAccessToken();
      response = await send(token);
    }

    // Decode the Django response.
    final data = jsonDecode(response.body);

    // Return the conversations if the request succeeds.
    if (response.statusCode == 200) {
      if (data is List) {
        return data;
      }

      throw Exception('Unexpected conversations response format.');
    }

    // Report an error if the request fails.
    if (data is Map<String, dynamic>) {
      throw Exception(
        data['message'] ?? data['detail'] ?? 'Failed to load conversations.',
      );
    }

    throw Exception('Failed to load conversations.');
  }


    // Retrieves one conversation, including its messages.
  static Future<Map<String, dynamic>> getConversation(int id) async {
    // Get the stored access token.
    var token = await getAccessToken();

    // Send a request for the selected conversation.
    Future<http.Response> send(String? accessToken) async {
      return _withNetworkErrorHandling(
        () => http.get(
          Uri.parse('$baseUrl/api/learning/conversations/$id/'),
          headers: {
            'Content-Type': 'application/json',
            if (accessToken != null && accessToken.isNotEmpty)
              'Authorization': 'Bearer $accessToken',
          },
        ),
      );
    }

    // Send the initial request.
    var response = await send(token);

    // Refresh the token and retry if authentication has expired.
    if (response.statusCode == 401 &&
        token != null &&
        token.isNotEmpty &&
        await refreshAccessToken()) {
      token = await getAccessToken();
      response = await send(token);
    }

    // Decode the Django response.
    final data = jsonDecode(response.body);

    // Return the conversation if the request succeeds.
    if (response.statusCode == 200 && data is Map<String, dynamic>) {
      return data;
    }

    // Report API errors.
    if (data is Map<String, dynamic>) {
      throw Exception(
        data['detail'] ?? data['message'] ?? 'Failed to load conversation.',
      );
    }

    throw Exception('Failed to load conversation.');
  }


    // Updates whether a conversation is pinned or unpinned.
  static Future<Map<String, dynamic>> setConversationPinned({
    required int conversationId,
    required bool isPinned,
  }) async {
    var token = await getAccessToken();

    // Sends the pin status update to Django.
    Future<http.Response> send(String? accessToken) {
      return _withNetworkErrorHandling(
        () => http.patch(
          Uri.parse('$baseUrl/api/learning/conversations/$conversationId/'),
          headers: {
            'Content-Type': 'application/json',
            if (accessToken != null && accessToken.isNotEmpty)
              'Authorization': 'Bearer $accessToken',
          },
          body: jsonEncode({'is_pinned': isPinned}),
        ),
      );
    }

    var response = await send(token);

    // Refreshes the access token and retries once if it has expired.
    if (response.statusCode == 401 &&
        token != null &&
        token.isNotEmpty &&
        await refreshAccessToken()) {
      token = await getAccessToken();
      response = await send(token);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 200) {
      return data;
    }

    throw Exception(data['detail'] ?? 'Failed to update pin status');
  }

  // Deletes a conversation belonging to the authenticated user.
  static Future<void> deleteConversation(int id) async {
    // Get the stored access token.
    var token = await getAccessToken();

    // Send the DELETE request.
    Future<http.Response> send(String? accessToken) async {
      return _withNetworkErrorHandling(
        () => http.delete(
          Uri.parse('$baseUrl/api/learning/conversations/$id/'),
          headers: {
            'Content-Type': 'application/json',
            if (accessToken != null && accessToken.isNotEmpty)
              'Authorization': 'Bearer $accessToken',
          },
        ),
      );
    }

    // Send the initial request.
    var response = await send(token);

    // Refresh the token and retry if authentication has expired.
    if (response.statusCode == 401 &&
        token != null &&
        token.isNotEmpty &&
        await refreshAccessToken()) {
      token = await getAccessToken();
      response = await send(token);
    }

    // Confirm that Django successfully deleted the conversation.
    if (response.statusCode != 204 && response.statusCode != 200) {
      final data = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : null;

      throw Exception(
        data is Map<String, dynamic>
            ? data['detail'] ?? 'Failed to delete conversation.'
            : 'Failed to delete conversation.',
      );
    }
  }

  // --------------------------------------------------
  // LEARNING CHAT
  // --------------------------------------------------

 // Sends a message to the chatbot inside a specific conversation.
static Future<Map<String, dynamic>> chat({
  required String message,
  required int conversationId,
}) async {
  try {
    // Get the stored access token.
    var token = await getAccessToken();

    // Send the chat request to Django with a timeout.
    Future<http.Response> send(String? accessToken) async {
      return await _withNetworkErrorHandling(
        () => http
            .post(
              Uri.parse('$baseUrl/api/learning/chat/'),
              headers: {
                'Content-Type': 'application/json',
                if (accessToken != null && accessToken.isNotEmpty)
                  'Authorization': 'Bearer $accessToken',
              },
              body: jsonEncode({
                'message': message,
                'conversation_id': conversationId,
              }),
            )
            .timeout(const Duration(seconds: 30)),
      );
    }

    // Send the initial request.
    var response = await send(token);

    // Refresh the token and retry if it has expired.
    if (response.statusCode == 401 &&
        token != null &&
        token.isNotEmpty &&
        await refreshAccessToken()) {
      token = await getAccessToken();
      response = await send(token);
    }

    // Decode the response safely.
    Map<String, dynamic> data = {};

    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } on FormatException {
      throw ApiException(
        'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
      );
    }

    // Return the chatbot response if successful.
    if (response.statusCode == 200) {
      return data;
    }

    // Handle authentication errors.
    if (response.statusCode == 401) {
      throw ApiException(
        'انتهت صلاحية جلسة الدخول. يرجى تسجيل الدخول مرة أخرى.',
      );
    }

    // Handle server errors.
    if (response.statusCode >= 500) {
      throw ApiException(
        'نواجه مشكلة في الخادم حالياً. يرجى المحاولة لاحقاً.',
      );
    }

    // Handle other HTTP errors.
    throw ApiException(
      data['message'] ??
          data['detail'] ??
          'تعذر إرسال رسالتك. يرجى المحاولة مرة أخرى.',
    );
  } on ApiException {
    rethrow;
  }
}
  // --------------------------------------------------
  // SAVE TOKENS
  // --------------------------------------------------

  static Future<void> _saveTokens(Map<String, dynamic> data) async {
    if (data['access'] != null) {
      await storage.write(
        key: 'access_token',
        value: data['access'].toString(),
      );
    }

    if (data['refresh'] != null) {
      await storage.write(
        key: 'refresh_token',
        value: data['refresh'].toString(),
      );
    }
  }

  // --------------------------------------------------
  // GET ACCESS TOKEN
  // --------------------------------------------------

  static Future<String?> getAccessToken() async {
    return await storage.read(key: 'access_token');
  }

  // --------------------------------------------------
  // GET REFRESH TOKEN
  // --------------------------------------------------

  static Future<String?> getRefreshToken() async {
    return await storage.read(key: 'refresh_token');
  }

  // --------------------------------------------------
  // REFRESH ACCESS TOKEN
  // --------------------------------------------------

  static Future<bool> refreshAccessToken() async {
    final refreshToken = await getRefreshToken();

    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }

    try {
      final response = await _withNetworkErrorHandling(
        () => http.post(
          Uri.parse('$baseUrl/api/auth/token/refresh/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh': refreshToken}),
        ),
      );

      if (response.statusCode != 200) {
        // Refresh token is no longer valid.
        await logout();
        return false;
      }

      final data = jsonDecode(response.body);

      if (data['access'] == null) {
        await logout();
        return false;
      }

      await storage.write(
        key: 'access_token',
        value: data['access'].toString(),
      );

      // This supports token rotation if you enable it
      // later in Django.
      if (data['refresh'] != null) {
        await storage.write(
          key: 'refresh_token',
          value: data['refresh'].toString(),
        );
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  // --------------------------------------------------
  // RESTORE SESSION
  // --------------------------------------------------

  static Future<bool> restoreSession() async {
    final accessToken = await getAccessToken();

    final refreshToken = await getRefreshToken();

    // No tokens -> user is logged out.
    if ((accessToken == null || accessToken.isEmpty) &&
        (refreshToken == null || refreshToken.isEmpty)) {
      return false;
    }

    // First try the existing access token.
    try {
      final response = await _withNetworkErrorHandling(
        () => http.get(
          Uri.parse('$baseUrl/api/auth/me/'),
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );

      if (response.statusCode == 200) {
        return true;
      }

      // Access token expired.
      if (response.statusCode == 401) {
        return await refreshAccessToken();
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  // --------------------------------------------------
  // GET CURRENT USER
  // --------------------------------------------------

  static Future<Map<String, dynamic>> getMe() async {
    String? token = await getAccessToken();

    if (token == null || token.isEmpty) {
      throw Exception('User is not authenticated');
    }

    var response = await _withNetworkErrorHandling(
      () => http.get(
        Uri.parse('$baseUrl/api/auth/me/'),
        headers: {'Authorization': 'Bearer $token'},
      ),
    );

    // Access token expired.
    if (response.statusCode == 401) {
      final refreshed = await refreshAccessToken();

      if (!refreshed) {
        throw Exception('Session expired. Please login again.');
      }

      token = await getAccessToken();

      // Retry request with new access token.
      response = await _withNetworkErrorHandling(
        () => http.get(
          Uri.parse('$baseUrl/api/auth/me/'),
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
    }

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data;
    }

    throw Exception(data['detail'] ?? 'Failed to get user');
  }

  // --------------------------------------------------
  // IS LOGGED IN
  // --------------------------------------------------

  static Future<bool> isLoggedIn() async {
    final accessToken = await getAccessToken();

    final refreshToken = await getRefreshToken();

    return (accessToken != null && accessToken.isNotEmpty) ||
        (refreshToken != null && refreshToken.isNotEmpty);
  }

  // --------------------------------------------------
  // LOGOUT
  // --------------------------------------------------

  static Future<void> logout() async {
    final accessToken = await storage.read(key: 'access_token');
    final refreshToken = await storage.read(key: 'refresh_token');

    try {
      if (accessToken != null && refreshToken != null) {
        final response = await _withNetworkErrorHandling(
          () => http.post(
            Uri.parse('$baseUrl/api/auth/logout/'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({'refresh': refreshToken}),
          ),
        );

        print('Logout status: ${response.statusCode}');
        print('Logout response: ${response.body}');
      }
    } catch (e) {
      print('Logout error: $e');
    } finally {
      // Always remove tokens from the device.
      await storage.delete(key: 'access_token');
      await storage.delete(key: 'refresh_token');
    }
  }
}
