import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api/api_client.dart';
import 'core/services/storage_service.dart';
import 'core/services/device_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/audio_lecture_player_service.dart';
import 'core/services/offline_sync_service.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/batch_provider.dart';
import 'providers/exam_provider.dart';
import 'providers/download_provider.dart';
import 'providers/shell_navigation_provider.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';

class AppHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) {
        if (host == 'aincharcha.com' || host == 'www.aincharcha.com' || host.contains('aincharcha')) {
          return true;
        }
        return false;
      };
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = AppHttpOverrides();

  // Global error boundary: prevent blank white screens in release builds
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('Uncaught async error: $error');
    return true;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: Colors.transparent,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: Color(0xFF0D9488), size: 36),
              const SizedBox(height: 8),
              const Text(
                'তথ্য লোড করতে সাময়িক সমস্যা হয়েছে। অনুগ্রহ করে পুনরায় চেষ্টা করুন।',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  };

  // Initialize fast local storage + HTTP client first, then launch UI immediately.
  // DeviceService & Firebase/Notification init run concurrently during the splash animation.
  await StorageService.init();
  ApiClient.init();
  final backgroundInitFuture = Future.wait([
    DeviceService.init(),
    NotificationService.init().then((_) => NotificationService.initFirebase()),
    AudioLecturePlayerService.instance.init(),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => BatchProvider()),
        ChangeNotifierProvider(create: (_) => ExamProvider()),
        ChangeNotifierProvider(create: (_) => DownloadProvider()),
        ChangeNotifierProvider(create: (_) => OfflineSyncService()),
        ChangeNotifierProvider(create: (_) => ShellNavigationProvider()),
      ],
      child: AincharchaApp(backgroundInitFuture: backgroundInitFuture),
    ),
  );
}

class AincharchaApp extends StatelessWidget {
  final Future<void> backgroundInitFuture;

  const AincharchaApp({
    super.key,
    required this.backgroundInitFuture,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isAuthenticated = context.select<AuthProvider, bool>((a) => a.isAuthenticated);

    return MaterialApp(
      title: 'আইনচর্চা',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(isGlass: themeProvider.isGlassmorphic),
      darkTheme: AppTheme.darkTheme(isGlass: themeProvider.isGlassmorphic),
      themeMode: themeProvider.themeMode,
      home: SplashScreen(backgroundInitFuture: backgroundInitFuture),
      routes: {
        '/home': (_) => isAuthenticated ? const MainShell() : const LoginScreen(),
      },
    );
  }
}