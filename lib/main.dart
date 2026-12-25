import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:geprekbrotherid/screens/admin%20screens/histori_transaksi.dart';
import 'package:geprekbrotherid/screens/admin%20screens/manage_menu_screen.dart';
import 'package:geprekbrotherid/screens/kasir%20screens/kasir_home_screen.dart';
import 'package:geprekbrotherid/screens/login/cek_sesi_screen.dart';
import 'package:geprekbrotherid/screens/admin%20screens/dashboard_screen.dart';
import 'package:geprekbrotherid/screens/login/login_screen.dart';
import 'package:geprekbrotherid/screens/profile_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  final supabaseKey = _supabasePublishableKey.isNotEmpty
      ? _supabasePublishableKey
      : _supabaseAnonKey;

  if (_supabaseUrl.isEmpty || supabaseKey.isEmpty) {
    throw StateError(
      'SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY (atau SUPABASE_ANON_KEY) '
      'wajib diisi melalui --dart-define atau --dart-define-from-file.',
    );
  }

  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: supabaseKey,
  );
  runApp(const MyApp());
}

final supabase = Supabase.instance.client;

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}

ThemeData buildGeprekTheme() {
  const primary = Color(0xFFE84A1B);
  const secondary = Color(0xFF0F3D4C);
  const surfaceBg = Color(0xFFFAF7F5);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: primary,
    primary: primary,
    secondary: secondary,
    surface: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: surfaceBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Color(0xFF18181B),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Geprek Brother',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _AppScrollBehavior(),
      theme: buildGeprekTheme(),
      home: const CekSesiScreen(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/products': (context) => const ManageMenuScreenAdmin(),
        '/orders': (context) => const OrdersScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/home') {
          final args = settings.arguments;
          String? initialRole;
          String? initialNama;
          if (args is Map) {
            initialRole = args['role']?.toString();
            initialNama = args['nama']?.toString();
          } else if (args is String) {
            initialRole = args;
          }
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => KasirHomeScreen(
              initialRole: initialRole,
              initialNama: initialNama,
            ),
          );
        }
        if (settings.name == '/dashboard') {
          final args = settings.arguments;
          String? initialRole;
          if (args is Map) {
            initialRole = args['role']?.toString();
          } else if (args is String) {
            initialRole = args;
          }
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => DashboardScreen(initialRole: initialRole),
          );
        }
        return null;
      },
    );
  }
}