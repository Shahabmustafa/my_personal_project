import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safishoe_app/core/constants/app_constants.dart';
import 'package:safishoe_app/core/storage/tab_scoped_supabase_storage.dart';
import 'package:safishoe_app/core/theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
  runApp(ProviderScope(child: const MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Safi Shoes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Har notification (SnackBar) top-right par, black background mein.
      builder: (context, child) {
        final size = MediaQuery.of(context).size;
        final narrow = size.width < 600;
        const boxWidth = 400.0;
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            snackBarTheme: SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.black,
              contentTextStyle: const TextStyle(
                  color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
              actionTextColor: const Color(0xFF8ED4AA),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              insetPadding: EdgeInsets.fromLTRB(
                narrow ? 12 : size.width - boxWidth - 24,
                0,
                narrow ? 12 : 24,
                // Bottom inset bada rakh kar snackbar ko upar le jate hain.
                (size.height - 120).clamp(0, double.infinity),
              ),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const AppGate(),
    );
  }
}

// ss-135 white size 9
// sf-19 red 9