import 'package:flutter/foundation.dart';

class AppConstants {
  AppConstants._();

  // Supabase projects:
  //   flutter run (debug)      → Testing (development)
  //   flutter build (release)  → Safi Shoe (production)
  // `--dart-define=APP_ENV=prod` ya `APP_ENV=dev` se kisi bhi mode mein
  // project badla ja sakta hai.
  static const String _env = String.fromEnvironment(
    'APP_ENV',
    defaultValue: kReleaseMode ? 'prod' : 'dev',
  );
  static const bool isProduction = _env == 'prod';

  static const String supabaseUrl = isProduction
      ? 'https://wzxungnehmsawaqfdker.supabase.co'
      : 'https://jjqhglmaxlcrusmmxwgi.supabase.co';
  static const String supabaseAnonKey = isProduction
      ? 'sb_publishable_VUpSb221MLYwTilAi8TODQ_BlJBXpKe'
      : 'sb_publishable_cS8IX_ntAcRH7YJErWi9YQ_fw8LzqXr';

  // SharedPreferences keys
  static const String keyUserId = 'user_id';
  static const String keyUserName = 'user_name';
  static const String keyUserEmail = 'user_email';
  static const String keyUserRole = 'user_role';
  static const String keyBranchIds = 'branch_ids';
  static const String keyWarehouseIds = 'warehouse_ids';
  static const String keyIsLoggedIn = 'is_logged_in';

  // Responsive breakpoints
  static const double mobileMaxWidth = 600;
  static const double tabletMaxWidth = 1024;
}
