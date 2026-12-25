import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:geprekbrotherid/service/app_cache_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color _primary = AppColors.primary;
  static const Color _surfaceBg = AppColors.surfaceBg;

  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isObscure = true;
  bool _isLoading = false;

  Future<String> _resolveEmail(String identifier) async {
    final raw = identifier.trim();
    if (raw.contains('@')) return raw;

    final rpcResult = await supabase.rpc(
      'get_email_by_nama',
      params: {'p_nama': raw},
    );
    final email = (rpcResult as String?)?.trim() ?? '';
    if (email.isEmpty) {
      throw const AuthException('Akun dengan nama tersebut tidak ditemukan.');
    }
    return email;
  }

  Future<void> _prosesLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isLoading = true);

    try {
      final emailToUse = await _resolveEmail(_identifierController.text);

      final authRes = await supabase.auth.signInWithPassword(
        email: emailToUse,
        password: _passwordController.text,
      );

      final user = authRes.user;
      if (user == null) {
        throw const AuthException('Sesi login tidak ditemukan.');
      }

      final profile = await supabase
          .from('profiles')
          .select('nama, email, role')
          .eq('id', user.id)
          .maybeSingle();

      if (profile != null) {
        await AppCacheService.cacheProfile(
          user.id,
          Map<String, dynamic>.from(profile),
        );
      }

      final role =
          (profile?['role'] as String?)?.toLowerCase().trim() ?? 'kasir';
      final targetRoute = role == 'admin' ? '/dashboard' : '/home';

      if (!mounted) return;
      Navigator.pushReplacementNamed(
        context,
        targetRoute,
        arguments: {'role': role, 'nama': profile?['nama']},
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      final msg =
          error.message.toLowerCase().contains('invalid login credentials')
          ? 'Email/nama atau password salah.'
          : error.message;
      _showSnack(msg, isError: true);
    } on PostgrestException catch (error) {
      if (!mounted) return;
      _showSnack('Gagal memuat profil: ${error.message}', isError: true);
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'Terjadi kesalahan koneksi. Periksa internet Anda.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade700,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
      prefixIcon: Icon(icon, color: Colors.grey.shade600),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _surfaceBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
    );
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Widget _buildBrandPanel() {
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _primary,
            AppColors.secondary.withValues(alpha: 0.92),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.point_of_sale_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Geprek Brother',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kelola Kasir &\nOperasional Lebih Cepat',
                style: TextStyle(
                  fontSize: 28,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Satu aplikasi untuk transaksi kasir, manajemen menu, riwayat order, dan laporan pendapatan harian.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              const SizedBox(height: 24),
              const _FeatureBullet(
                icon: Icons.bolt_rounded,
                text: 'Transaksi POS cepat & responsif',
              ),
              const SizedBox(height: 10),
              const _FeatureBullet(
                icon: Icons.inventory_2_outlined,
                text: 'Atur menu & ketersediaan real-time',
              ),
              const SizedBox(height: 10),
              const _FeatureBullet(
                icon: Icons.picture_as_pdf_outlined,
                text: 'Rekap order & ekspor laporan PDF',
              ),
            ],
          ),
          Text(
            'Android · iPhone · Desktop',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.72),
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm({required bool isSplit, required bool isCompact}) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isSplit) ...[
            Center(
              child: Container(
                width: isCompact ? 54 : 60,
                height: isCompact ? 54 : 60,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_primary, _primary.withValues(alpha: 0.72)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.point_of_sale_rounded,
                  color: Colors.white,
                  size: isCompact ? 27 : 30,
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],
          Text(
            isSplit ? 'Masuk ke Akun' : 'Selamat Datang wahai Geprek Brother!',
            textAlign: isSplit ? TextAlign.left : TextAlign.center,
            style: TextStyle(
              fontSize: isCompact ? 20 : 24,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Silahkan Masuk menggunakan nama akun atau email',
            textAlign: isSplit ? TextAlign.left : TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _identifierController,
            enabled: !_isLoading,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            decoration: _inputDecoration(
              label: 'Nama atau Email',
              hint: 'contoh: kasir1 atau kasir@email.com',
              icon: Icons.person_outline_rounded,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Nama atau email tidak boleh kosong';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _passwordController,
            enabled: !_isLoading,
            obscureText: _isObscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _isLoading ? null : _prosesLogin(),
            decoration: _inputDecoration(
              label: 'Password',
              hint: 'Minimal 6 karakter',
              icon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                icon: Icon(
                  _isObscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _isObscure = !_isObscure),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Password tidak boleh kosong';
              }
              if (value.length < 6) {
                return 'Password minimal 6 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _isLoading ? null : _prosesLogin,
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.3,
                      ),
                    )
                  : const Text(
                      'Masuk',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isSplit = screenWidth >= 900;
    final isCompact = screenWidth < 380;

    return Scaffold(
      backgroundColor: _surfaceBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 16 : 24,
              vertical: 20,
            ),
            child: isSplit
                ? ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 11, child: _buildBrandPanel()),
                            Expanded(
                              flex: 10,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 40,
                                    vertical: 44,
                                  ),
                                  child: _buildLoginForm(
                                    isSplit: true,
                                    isCompact: false,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        isCompact ? 18 : 24,
                        isCompact ? 24 : 28,
                        isCompact ? 18 : 24,
                        isCompact ? 20 : 24,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: _buildLoginForm(
                        isSplit: false,
                        isCompact: isCompact,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _FeatureBullet extends StatelessWidget {
  const _FeatureBullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 17, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ),
      ],
    );
  }
}
