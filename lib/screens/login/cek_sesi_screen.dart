import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CekSesiScreen extends StatefulWidget {
  const CekSesiScreen({super.key});

  @override
  State<CekSesiScreen> createState() => _CekSesiScreenState();
}

class _CekSesiScreenState extends State<CekSesiScreen> {

  @override
  void initState() {
    super.initState();
    _inisialisasiAplikasi();
  }

  Future<void> _inisialisasiAplikasi() async {
    await Future.delayed(const Duration(seconds: 2));

    final session = supabase.auth.currentSession;
    FlutterNativeSplash.remove();
    if (!mounted) return;

    if (session == null) {
      Navigator.pushReplacementNamed(context, '/login');
      return;
    }

    String role = 'kasir';
    String nama = '';

    try {
      final profile = await supabase
          .from('profiles')
          .select('role, nama')
          .eq('id', session.user.id)
          .maybeSingle();

      final rawRole = (profile?['role'] as String?)?.toLowerCase().trim();
      if (rawRole != null && rawRole.isNotEmpty) {
        role = rawRole;
      }
      nama = (profile?['nama'] as String?)?.trim() ?? '';
    } on PostgrestException {
      // Fallback aman ke 'kasir' jika query gagal atau terblokir RLS.
    } catch (_) {
      // Fallback aman ke 'kasir' untuk error jaringan tak terduga.
    }

    if (!mounted) return;

    if (role == 'admin') {
      Navigator.pushReplacementNamed(
        context,
        '/dashboard',
        arguments: {'role': 'admin', 'nama': nama},
      );
    } else {
      Navigator.pushReplacementNamed(
        context,
        '/home',
        arguments: {'role': role, 'nama': nama},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: isWide ? 88 : 76,
                  height: isWide ? 88 : 76,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primary,
                        AppColors.primary.withValues(alpha: 0.78),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(
                    Icons.point_of_sale_rounded,
                    size: isWide ? 44 : 38,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Geprek Brother',
                  style: TextStyle(
                    fontSize: isWide ? 24 : 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Menyiapkan sesi Anda...',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}