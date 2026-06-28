import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_notifier/local_notifier.dart';
import 'providers/app_state.dart';
import 'theme/app_theme.dart';
import 'screens/navigation_shell.dart';
import 'screens/auth_screen.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Supabase using new loopofis project credentials
  await Supabase.initialize(
    url: 'https://nafsvsxrbdifzfsxasix.supabase.co',
    anonKey: 'sb_publishable_v1xiN4IFelp3WOCxRjJYOg_bx9hE3NW',
  );

  // Initialize OneSignal only on supported mobile platforms
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
    OneSignal.initialize("1ae7e96e-ff5c-421b-b246-63d41ef20bca");
    OneSignal.Notifications.requestPermission(true);
    NotificationService.setupNotificationClickListener();
  }

  // Initialize local_notifier for desktop notifications
  if (!kIsWeb && (Platform.isMacOS || Platform.isWindows)) {
    await localNotifier.setup(
      appName: 'LoopOfis',
      shortcutPolicy: ShortcutPolicy.requireCreate,
    );
  }
  
  runApp(const LoopOfisApp());
}

class LoopOfisApp extends StatelessWidget {
  const LoopOfisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: Consumer<AppState>(
        builder: (context, appState, _) {
          return MaterialApp(
            navigatorKey: NotificationService.navigatorKey,
            title: 'LoopOfis',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.system, // Match system light/dark theme automatically
            home: appState.isLoading
                ? const Scaffold(
                    body: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                : appState.isAuthenticated
                    ? const NavigationShell()
                    : const AuthScreen(),
          );
        },
      ),
    );
  }
}
