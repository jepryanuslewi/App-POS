import 'package:flutter/material.dart';
import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/screens/widgets/responsive_layout.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({
    super.key,
    required this.activeEmail,
    this.primaryColor = AppColors.primary,
    this.surfaceColor = AppColors.surfaceBg,
    this.onResult,
  });

  final String activeEmail;
  final Color primaryColor;
  final Color surfaceColor;
  final void Function(String message, {bool isError})? onResult;

  static Future<void> show(
    BuildContext context, {
    required String activeEmail,
    Color primaryColor = AppColors.primary,
    Color surfaceColor = AppColors.surfaceBg,
    void Function(String message, {bool isError})? onResult,
  }) {
    if (activeEmail.trim().isEmpty) {
      onResult?.call(
        'Email akun tidak ditemukan untuk verifikasi.',
        isError: true,
      );
      return Future.value();
    }

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ChangePasswordDialog(
        activeEmail: activeEmail.trim(),
        primaryColor: primaryColor,
        surfaceColor: surfaceColor,
        onResult: onResult,
      ),
    );
  }

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSaving = false;

  String? _currentError;
  String? _newError;
  String? _confirmError;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _clearFieldErrors({
    bool current = false,
    bool newPass = false,
    bool confirm = false,
  }) {
    if ((!current || _currentError == null) &&
        (!newPass || _newError == null) &&
        (!confirm || _confirmError == null)) {
      return;
    }
    setState(() {
      if (current) _currentError = null;
      if (newPass) _newError = null;
      if (confirm) _confirmError = null;
    });
  }

  int _passwordStrength(String value) {
    if (value.isEmpty) return 0;
    int score = 0;
    if (value.length >= 6) score++;
    if (value.length >= 10 ||
        (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[0-9]').hasMatch(value))) {
      score++;
    }
    if (value.length >= 8 &&
        RegExp(r'[A-Za-z]').hasMatch(value) &&
        RegExp(r'[0-9]').hasMatch(value) &&
        RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      score++;
    }
    return score.clamp(1, 3);
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
    String? errorText,
  }) {
    return InputDecoration(
      labelText: label,
      errorText: errorText,
      errorMaxLines: 2,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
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
    _clearFieldErrors(current: true, newPass: true, confirm: true);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await supabase.auth.signInWithPassword(
        email: widget.activeEmail,
        password: _currentCtrl.text,
      );

      await supabase.auth.updateUser(
        UserAttributes(password: _passwordCtrl.text),
      );

      if (!mounted) return;
      Navigator.pop(context);
      widget.onResult?.call('Password berhasil diperbarui.');
    } on AuthException catch (e) {
      if (!mounted) return;
      final msg = e.message.toLowerCase();
      final isWrongCurrent =
          msg.contains('invalid login credentials') ||
          msg.contains('invalid_credentials');

      setState(() {
        _isSaving = false;
        if (isWrongCurrent) {
          _currentError = 'Password sekarang salah.';
        } else if (msg.contains('same_password') ||
            msg.contains('different from the old password')) {
          _newError = 'Harus berbeda dari password sekarang.';
        } else if (msg.contains('weak') || msg.contains('at least')) {
          _newError = e.message;
        } else {
          _newError = 'Gagal ubah password: ${e.message}';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _newError = 'Gagal ubah password: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final strength = _passwordStrength(_passwordCtrl.text);
    final strengthLabel = switch (strength) {
      1 => 'Lemah',
      2 => 'Sedang',
      3 => 'Kuat',
      _ => '',
    };
    final strengthColor = switch (strength) {
      1 => Colors.red.shade500,
      2 => Colors.amber.shade700,
      3 => Colors.green.shade600,
      _ => Colors.grey.shade300,
    };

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
                        Icons.lock_reset_rounded,
                        color: widget.primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ubah Password',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            widget.activeEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                  controller: _currentCtrl,
                  enabled: !_isSaving,
                  obscureText: _obscureCurrent,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _clearFieldErrors(current: true),
                  decoration: _inputDecoration(
                    label: 'Password Sekarang',
                    icon: Icons.password_outlined,
                    errorText: _currentError,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureCurrent
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscureCurrent = !_obscureCurrent),
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Password sekarang wajib diisi';
                    }
                    return null;
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: Colors.grey.shade200)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'PASSWORD BARU',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: Colors.grey.shade200)),
                    ],
                  ),
                ),
                TextFormField(
                  controller: _passwordCtrl,
                  enabled: !_isSaving,
                  obscureText: _obscureNew,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    _clearFieldErrors(newPass: true, confirm: true);
                    setState(() {});
                  },
                  decoration: _inputDecoration(
                    label: 'Password Baru',
                    icon: Icons.lock_outline,
                    errorText: _newError,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureNew
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscureNew = !_obscureNew),
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Password baru wajib diisi';
                    }
                    if (val.length < 6) {
                      return 'Minimal 6 karakter';
                    }
                    if (val == _currentCtrl.text) {
                      return 'Harus berbeda dari password sekarang';
                    }
                    return null;
                  },
                ),
                if (_passwordCtrl.text.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: strength / 3,
                            minHeight: 5,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              strengthColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        strengthLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: strengthColor,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmCtrl,
                  enabled: !_isSaving,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => _clearFieldErrors(confirm: true),
                  onFieldSubmitted: (_) => _isSaving ? null : _submit(),
                  decoration: _inputDecoration(
                    label: 'Konfirmasi Password Baru',
                    icon: Icons.verified_user_outlined,
                    errorText: _confirmError,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                  validator: (val) {
                    if (val != _passwordCtrl.text) {
                      return 'Konfirmasi password tidak sama';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _isSaving ? null : () => Navigator.pop(context),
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
                                'Perbarui',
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

class PasswordSecurityCard extends StatelessWidget {
  const PasswordSecurityCard({
    super.key,
    required this.activeEmail,
    required this.onResult,
    this.primaryColor = AppColors.primary,
    this.surfaceColor = AppColors.surfaceBg,
  });

  final String activeEmail;
  final void Function(String message, {bool isError}) onResult;
  final Color primaryColor;
  final Color surfaceColor;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: () => ChangePasswordDialog.show(
        context,
        activeEmail: activeEmail,
        primaryColor: primaryColor,
        surfaceColor: surfaceColor,
        onResult: onResult,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: primaryColor,
        side: BorderSide(color: primaryColor.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: const Text('Ubah Password'),
    );

    final infoRow = Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.lock_outline,
            color: primaryColor,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Password',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '••••••••••••',
                style: TextStyle(
                  color: Colors.grey.shade500,
                  letterSpacing: 1.5,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 340;
          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                infoRow,
                const SizedBox(height: 12),
                button,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: infoRow),
              const SizedBox(width: 10),
              button,
            ],
          );
        },
      ),
    );
  }
}