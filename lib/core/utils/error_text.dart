import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, PostgrestException;

/// Network na hone par bhi raw URL / "ClientException" dikhane ke bajaye
/// saaf message — baqi errors ka text wahi rehta hai.
const noInternetMessage =
    'No internet connection. Please check your connection and try again.';

bool isNetworkError(Object? e) {
  final s = (e ?? '').toString().toLowerCase();
  return s.contains('failed to fetch') ||
      s.contains('socketexception') ||
      s.contains('failed host lookup') ||
      s.contains('xmlhttprequest error') ||
      s.contains('network is unreachable') ||
      s.contains('connection refused') ||
      s.contains('connection closed') ||
      s.contains('connection reset') ||
      s.contains('connection timed out') ||
      s.contains('timeoutexception') ||
      s.contains('authretryablefetchexception') ||
      s.contains('clientexception with socketexception');
}

/// Supabase Auth ke error code ko user ke samajhne wale message mein badalta hai.
/// Raw `AuthApiException(message: ..., statusCode: 400, code: ...)` kabhi nahi.
String _authMessage(AuthException e) {
  switch (e.code) {
    case 'invalid_credentials':
      return 'Incorrect email or password. Please try again.';
    case 'email_not_confirmed':
      return 'Your email is not confirmed yet. Please confirm it and try again.';
    case 'user_banned':
      return 'This account has been disabled. Please contact the administrator.';
    case 'user_not_found':
      return 'No account was found with this email.';
    case 'over_request_rate_limit':
    case 'over_email_send_rate_limit':
    case 'over_sms_send_rate_limit':
      return 'Too many attempts. Please wait a minute and try again.';
    case 'weak_password':
      return 'Password is too weak. Please choose a stronger password.';
    case 'same_password':
      return 'The new password must be different from the old one.';
    case 'email_exists':
    case 'user_already_exists':
      return 'A user with this email already exists.';
    case 'session_expired':
    case 'session_not_found':
    case 'refresh_token_not_found':
    case 'refresh_token_already_used':
      return 'Your session has expired. Please log in again.';
  }
  final msg = e.message.trim();
  return msg.isEmpty ? 'Authentication failed. Please try again.' : msg;
}

/// UI ke liye error text: network issue → "No internet connection…",
/// warna `Exception: ` hata kar asal message.
String friendlyError(Object? e, {String prefix = ''}) {
  if (isNetworkError(e)) return noInternetMessage;
  // Database ka raise exception text seedha dikhao — "PostgrestException(
  // message: …, code: …)" wala raw wrapper nahi.
  if (e is AuthException) return '$prefix${_authMessage(e)}';
  if (e is PostgrestException && e.message.trim().isNotEmpty) {
    return '$prefix${e.message.trim()}';
  }
  final msg = (e ?? 'Unknown error').toString().replaceFirst(
    RegExp(r'^Exception: '),
    '',
  );
  return '$prefix$msg';
}
