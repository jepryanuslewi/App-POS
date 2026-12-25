import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/change_password_card.dart';
import 'package:geprekbrotherid/screens/widgets/profile_info_card.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:geprekbrotherid/service/app_cache_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _nama = '';
  String _email = '';
  String _pendingEmail = '';
  String _role = 'kasir';

  bool _isLoadingProfile = true;
  bool _isLoggingOut = false;

  static const Color _primary = AppColors.primary;
  static const Color _surfaceBg = AppColors.surfaceBg;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoadingProfile = false);
      return;
    }

    setState(() => _isLoadingProfile = true);
    try {
      final data = await AppCacheService.getProfile(
        user.id,
        onCached: (cached) {
          if (!mounted) return;
          setState(() {
            _nama = (cached['nama'] as String?)?.trim() ?? '';
            _email = ((cached['email'] as String?) ?? (user.email ?? '')).trim();
            _pendingEmail = (user.newEmail ?? '').trim();
            _role = ((cached['role'] as String?) ?? 'kasir').toLowerCase().trim();
            _isLoadingProfile = false;
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _nama = (data?['nama'] as String?)?.trim() ?? '';
        _email = ((data?['email'] as String?) ?? (user.email ?? '')).trim();
        _pendingEmail = (user.newEmail ?? '').trim();
        _role = ((data?['role'] as String?) ?? 'kasir').toLowerCase().trim();
        _isLoadingProfile = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingProfile = false);
      _showSnack('Gagal memuat profil: ${e.message}', isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingProfile = false);
      _showSnack('Gagal memuat profil: $e', isError: true);
    }
  }

  String get _initials {
    final source = _nama.isNotEmpty ? _nama : _email;
    if (source.isEmpty) return 'U';
    final parts = source
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return source.substring(0, source.length >= 2 ? 2 : 1).toUpperCase();
  }

  Future<void> _logout() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Sesi kerja saat ini akan diakhiri. Yakin ingin logout?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (konfirmasi != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    try {
      await AppCacheService.clearProfileOnLogout();
      await supabase.auth.signOut();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Gagal logout: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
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

  Widget _buildHeroCard(bool isAdmin) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_primary, _primary.withValues(alpha: 0.72)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: Text(
              _initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _nama.isEmpty ? 'Pengguna' : _nama,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  _email.isEmpty ? '-' : _email,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isAdmin
                        ? Colors.amber.shade50
                        : _primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isAdmin
                          ? Colors.amber.shade300
                          : _primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    isAdmin ? 'ADMIN' : 'KASIR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: isAdmin ? Colors.amber.shade900 : _primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton() {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _isLoggingOut ? null : _logout,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red.shade600,
          backgroundColor: Colors.red.shade50.withValues(alpha: 0.45),
          side: BorderSide(color: Colors.red.shade200),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: _isLoggingOut
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  color: Colors.red.shade600,
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.logout_rounded),
        label: const Text(
          'Logout',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _role == 'admin';

    final profileInfoCard = ProfileInfoCard(
      nama: _nama,
      email: _email,
      role: _role,
      pendingEmail: _pendingEmail,
      primaryColor: _primary,
      surfaceColor: _surfaceBg,
      onUpdated:
          ({required nama, required email, required pendingEmail}) {
            setState(() {
              _nama = nama;
              _email = email;
              _pendingEmail = pendingEmail;
            });
            final user = supabase.auth.currentUser;
            if (user != null) {
              AppCacheService.cacheProfile(user.id, {
                'nama': nama,
                'email': email,
                'role': _role,
              });
            }
          },
      onResult: (msg, {isError = false}) => _showSnack(msg, isError: isError),
    );

    final passwordCard = PasswordSecurityCard(
      activeEmail: supabase.auth.currentUser?.email ?? _email,
      primaryColor: _primary,
      surfaceColor: _surfaceBg,
      onResult: (msg, {isError = false}) => _showSnack(msg, isError: isError),
    );

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        title: const Text(
          'Profile Akun',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: Colors.grey.shade200),
        ),
      ),
      body: _isLoadingProfile
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : SafeArea(
              top: false,
              child: RefreshIndicator(
                color: _primary,
                onRefresh: _loadProfile,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final isTwoColumn = width >= 820;
                    final horizontalPad = Responsive.horizontalPadding(width);

                    return ResponsiveContent(
                      maxWidth: isTwoColumn ? 980 : 620,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          20,
                          horizontalPad,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        children: isTwoColumn
                            ? [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 5,
                                      child: Column(
                                        children: [
                                          _buildHeroCard(isAdmin),
                                          const SizedBox(height: 16),
                                          _buildLogoutButton(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      flex: 7,
                                      child: Column(
                                        children: [
                                          profileInfoCard,
                                          const SizedBox(height: 14),
                                          passwordCard,
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ]
                            : [
                                _buildHeroCard(isAdmin),
                                const SizedBox(height: 14),
                                profileInfoCard,
                                const SizedBox(height: 14),
                                passwordCard,
                                const SizedBox(height: 24),
                                _buildLogoutButton(),
                              ],
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}

