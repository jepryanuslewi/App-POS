import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EditProfileDialog extends StatefulWidget {
  const EditProfileDialog({
    super.key,
    required this.nama,
    required this.email,
    this.primaryColor = AppColors.primary,
    this.surfaceColor = AppColors.surfaceBg,
    this.onUpdated,
    this.onResult,
  });

  final String nama;
  final String email;
  final Color primaryColor;
  final Color surfaceColor;
  final void Function({
    required String nama,
    required String email,
    required String pendingEmail,
  })?
  onUpdated;
  final void Function(String message, {bool isError})? onResult;

  static Future<void> show(
    BuildContext context, {
    required String nama,
    required String email,
    Color primaryColor = AppColors.primary,
    Color surfaceColor = AppColors.surfaceBg,
    void Function({
      required String nama,
      required String email,
      required String pendingEmail,
    })?
    onUpdated,
    void Function(String message, {bool isError})? onResult,
  }) {
    final user = supabase.auth.currentUser;
    if (user == null) {
      onResult?.call('Sesi login tidak ditemukan.', isError: true);
      return Future.value();
    }

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EditProfileDialog(
        nama: nama,
        email: email,
        primaryColor: primaryColor,
        surfaceColor: surfaceColor,
        onUpdated: onUpdated,
        onResult: onResult,
      ),
    );
  }

  @override
  State<EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaCtrl;
  late final TextEditingController _emailCtrl;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _namaCtrl = TextEditingController(text: widget.nama);
    _emailCtrl = TextEditingController(text: widget.email);
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: widget.surfaceColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: widget.primaryColor, width: 1.5),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final user = supabase.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Sesi login tidak ditemukan.');
      return;
    }

    final namaBaru = _namaCtrl.text.trim();
    final emailBaru = _emailCtrl.text.trim();
    final emailLama = (user.email ?? widget.email).trim();
    final emailBerubah = emailBaru.toLowerCase() != emailLama.toLowerCase();

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await supabase
          .from('profiles')
          .update({'nama': namaBaru})
          .eq('id', user.id);

      if (emailBerubah) {
        await supabase.auth.updateUser(
          UserAttributes(email: emailBaru, data: {'nama': namaBaru}),
        );
      } else {
        await supabase.auth.updateUser(
          UserAttributes(data: {'nama': namaBaru}),
        );
      }

      if (!mounted) return;
      Navigator.pop(context);

      widget.onUpdated?.call(
        nama: namaBaru,
        email: emailBerubah ? widget.email : emailBaru,
        pendingEmail: emailBerubah ? emailBaru : '',
      );
      widget.onResult?.call(
        emailBerubah
            ? 'Nama tersimpan. Cek inbox email baru untuk verifikasi perubahan email.'
            : 'Profil berhasil diperbarui.',
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Gagal ubah email: ${e.message}';
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e.code == '23505'
            ? 'Nama sudah digunakan akun lain.'
            : 'Gagal simpan profil: ${e.message}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Gagal simpan profil: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: widget.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.manage_accounts_outlined,
                        color: widget.primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Edit Profil',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            'Perbarui nama atau alamat email',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _namaCtrl,
                  enabled: !_isSaving,
                  textInputAction: TextInputAction.next,
                  decoration: _inputDecoration(
                    label: 'Nama Lengkap',
                    icon: Icons.badge_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Nama tidak boleh kosong';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _isSaving ? null : _submit(),
                  decoration: _inputDecoration(
                    label: 'Email',
                    icon: Icons.email_outlined,
                  ),
                  validator: (val) {
                    final text = val?.trim() ?? '';
                    if (text.isEmpty) return 'Email wajib diisi';
                    if (!text.contains('@') || !text.contains('.')) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: Colors.red.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.red.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.black87,
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isSaving ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: widget.primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Simpan',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileInfoCard extends StatelessWidget {
  const ProfileInfoCard({
    super.key,
    required this.nama,
    required this.email,
    required this.role,
    this.pendingEmail = '',
    this.primaryColor = AppColors.primary,
    this.surfaceColor = AppColors.surfaceBg,
    this.onUpdated,
    this.onResult,
  });

  final String nama;
  final String email;
  final String role;
  final String pendingEmail;
  final Color primaryColor;
  final Color surfaceColor;
  final void Function({
    required String nama,
    required String email,
    required String pendingEmail,
  })?
  onUpdated;
  final void Function(String message, {bool isError})? onResult;

  @override
  Widget build(BuildContext context) {
    final normalizedRole = role.toLowerCase().trim();
    final isAdmin = normalizedRole == 'admin';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Informasi Profil',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isAdmin
                          ? Colors.amber.shade50
                          : primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isAdmin
                            ? Colors.amber.shade300
                            : primaryColor.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      isAdmin ? 'ADMIN' : 'KASIR',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: isAdmin ? Colors.amber.shade900 : primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () => EditProfileDialog.show(
                  context,
                  nama: nama,
                  email: email,
                  primaryColor: primaryColor,
                  surfaceColor: surfaceColor,
                  onUpdated: onUpdated,
                  onResult: onResult,
                ),
                style: TextButton.styleFrom(
                  foregroundColor: primaryColor,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Edit'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _InfoItem(
            icon: Icons.badge_outlined,
            label: 'Nama',
            value: nama.isEmpty ? '-' : nama,
            surfaceColor: surfaceColor,
          ),
          const SizedBox(height: 10),
          _InfoItem(
            icon: Icons.email_outlined,
            label: 'Email',
            value: email.isEmpty ? '-' : email,
            surfaceColor: surfaceColor,
          ),
          if (pendingEmail.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.mark_email_unread_outlined,
                    size: 18,
                    color: Colors.orange.shade800,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Menunggu verifikasi email baru: $pendingEmail',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.orange.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.surfaceColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
