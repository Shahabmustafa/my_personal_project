import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/constants/app_constants.dart';
import 'package:safishoe_app/core/storage/tab_scoped_supabase_storage.dart';
import 'package:safishoe_app/core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toastification/toastification.dart';
import 'features/auth/presentation/screens/app_gate.dart';
import 'features/website/website_app.dart';

final supabase = Supabase.instance.client;

void main()async{
  WidgetsFlutterBinding.ensureInitialized();

  // Debug web: Flutter ka default error dump (widget inspector) kuch errors par
  // khud crash ho jata hai aur asli wajah chhup jati hai. Isliye asli
  // exception + stack seedha print karte hain.
  if (kDebugMode) {
    FlutterError.onError = (details) {
      debugPrint('=== FLUTTER ERROR ===\n${details.exceptionAsString()}\n'
          '${details.stack}\n=== END ===');
    };
  }

  // Web serves the POS at /, and the customer website at /shop.
  // Desktop/mobile builds always run the POS.
  if (kIsWeb && Uri.base.path.startsWith('/shop')) {
    runApp(const ProviderScope(child: WebsiteApp()));
    return;
  }

  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    publishableKey: AppConstants.supabaseAnonKey,
    // On web, keep each browser tab's login session in that tab only —
    // otherwise logging in as one role in another tab overwrites the shared
    // localStorage session used by every tab on the same origin.
    authOptions: FlutterAuthClientOptions(
      localStorage: TabScopedLocalStorage(
        persistSessionKey:
            'sb-${Uri.parse(AppConstants.supabaseUrl).host.split(".").first}-auth-token',
      ),
      pkceAsyncStorage: TabScopedGotrueAsyncStorage(),
    ),
  );
  // Toast messages (AppToast) ke liye wrapper.
  runApp(const ProviderScope(child: ToastificationWrapper(child: MyApp())));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Safi Shoes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AppGate(),
    );
  }
}

// ss-135 white size 9
// sf-19 red 9