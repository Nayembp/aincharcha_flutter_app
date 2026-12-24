import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api/api_client.dart';
import 'core/services/storage_service.dart';
import 'core/services/device_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/offline_sync_service.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/batch_provider.dart';
import 'providers/exam_provider.dart';
import 'providers/download_provider.dart';
import 'providers/shell_navigation_provider.dart';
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

  // Initialize Core Services
  await StorageService.init();
  await DeviceService.init();
  await NotificationService.init();
  await NotificationService.initFirebase();
  ApiClient.init();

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
      child: const AincharchaApp(),
    ),
  );
}

class AincharchaApp extends StatelessWidget {
  const AincharchaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context);

    return MaterialApp(
      title: 'আইনচর্চা',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(isGlass: themeProvider.isGlassmorphic),
      darkTheme: AppTheme.darkTheme(isGlass: themeProvider.isGlassmorphic),
      themeMode: themeProvider.themeMode,
      home: auth.isAuthenticated ? const MainShell() : const LoginScreen(),
    );
  }
}