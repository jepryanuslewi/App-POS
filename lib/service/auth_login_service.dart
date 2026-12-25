import 'package:geprekbrotherid/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthLoginService {
  static Future<AuthResponse> signInWithNameOrEmail({
    required String identifier,
    required String password,
  }) async {
    final raw = identifier.trim();
    if (raw.isEmpty) {
      throw const AuthException('Nama atau email wajib diisi.');
    }

    String emailToUse;
    if (raw.contains('@')) {
      emailToUse = raw;
    } else {
      final rpcResult = await supabase.rpc(
        'get_email_by_nama',
        params: {'p_nama': raw},
      );
      final resolvedEmail = (rpcResult as String?)?.trim() ?? '';
      if (resolvedEmail.isEmpty) {
        throw const AuthException('Akun dengan nama tersebut tidak ditemukan.');
      }
      emailToUse = resolvedEmail;
    }

    return supabase.auth.signInWithPassword(
      email: emailToUse,
      password: password,
    );
  }
}