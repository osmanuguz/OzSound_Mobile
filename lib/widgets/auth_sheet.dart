import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';

/// OzSound Giriş Yap / Kayıt Ol alt sayfası.
/// Hem E-posta & Şifre (tüm Huawei/Android cihazlarda GMS olmadan çalışır)
/// hem de Google ile Devam Et seçeneğini sunar.
Future<bool> showAuthSheet(BuildContext context) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _AuthSheet(),
  );
  return result == true;
}

class _AuthSheet extends StatefulWidget {
  const _AuthSheet();

  @override
  State<_AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends State<_AuthSheet> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _isRegister = false;
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    final cloud = context.read<CloudSyncService>();
    final isEn = context.read<MusicProvider>().lang == 'en';

    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    final String? err;
    if (_isRegister) {
      err = await cloud.registerWithEmail(
        email: _emailCtrl.text,
        password: _passCtrl.text,
        displayName: _nameCtrl.text,
        isEn: isEn,
      );
    } else {
      err = await cloud.signInWithEmail(
        email: _emailCtrl.text,
        password: _passCtrl.text,
        isEn: isEn,
      );
    }

    if (!mounted) return;
    setState(() => _loading = false);

    if (err != null) {
      setState(() => _error = err);
      return;
    }

    Navigator.of(context).pop(true);
  }

  Future<void> _submitGoogle() async {
    final cloud = context.read<CloudSyncService>();
    final isEn = context.read<MusicProvider>().lang == 'en';

    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    final err = await cloud.signInWithGoogle(isEn: isEn);
    if (!mounted) return;
    setState(() => _loading = false);

    if (err != null) {
      setState(() => _error = err);
      return;
    }

    if (cloud.user != null) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _resetPassword() async {
    final cloud = context.read<CloudSyncService>();
    final isEn = context.read<MusicProvider>().lang == 'en';

    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    final err = await cloud.sendPasswordReset(_emailCtrl.text, isEn: isEn);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (err != null) {
        _error = err;
      } else {
        _info = isEn
            ? 'Password reset email sent. Check your inbox.'
            : 'Şifre sıfırlama bağlantısı e-posta adresinize gönderildi.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final isEn = music.lang == 'en';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF141414) : Colors.white;
    final cardBg = isDark ? const Color(0xFF1F1F1F) : const Color(0xFFF3F4F6);
    final fg = isDark ? Colors.white : const Color(0xFF111827);
    final muted = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    const accent = Color(0xFFFF5500);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: isDark ? Colors.white12 : Colors.black12,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: muted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isRegister
                    ? (isEn ? 'Create OzSound Account' : 'OzSound Hesabı Oluştur')
                    : (isEn ? 'Sign In to OzSound' : 'OzSound\'a Giriş Yap'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
              const SizedBox(height: 14),

              // Giriş Yap / Kayıt Ol sekme seçici
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _loading
                            ? null
                            : () => setState(() {
                                  _isRegister = false;
                                  _error = null;
                                  _info = null;
                                }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_isRegister ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isEn ? 'Sign In' : 'Giriş Yap',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: !_isRegister ? Colors.white : muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: _loading
                            ? null
                            : () => setState(() {
                                  _isRegister = true;
                                  _error = null;
                                  _info = null;
                                }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isRegister ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isEn ? 'Sign Up' : 'Kayıt Ol',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _isRegister ? Colors.white : muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_isRegister) ...[
                TextField(
                  controller: _nameCtrl,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: fg),
                  decoration: InputDecoration(
                    labelText: isEn ? 'Display Name' : 'Ad / Sanatçı Adı',
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: TextStyle(color: fg),
                decoration: InputDecoration(
                  labelText: isEn ? 'Email' : 'E-posta',
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _loading ? null : _submitEmail(),
                style: TextStyle(color: fg),
                decoration: InputDecoration(
                  labelText: isEn ? 'Password' : 'Şifre',
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                      color: muted,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),

              if (!_isRegister)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : _resetPassword,
                    child: Text(
                      isEn ? 'Forgot password?' : 'Şifremi unuttum',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ),
                )
              else
                const SizedBox(height: 12),

              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              if (_info != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _info!,
                    style: const TextStyle(color: Colors.greenAccent, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              ElevatedButton(
                onPressed: _loading ? null : _submitEmail,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isRegister
                            ? (isEn ? 'Create Account' : 'Kayıt Ol')
                            : (isEn ? 'Sign In' : 'Giriş Yap'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
              ),

              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: Divider(color: muted.withValues(alpha: 0.3))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      isEn ? 'or' : 'veya',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ),
                  Expanded(child: Divider(color: muted.withValues(alpha: 0.3))),
                ],
              ),
              const SizedBox(height: 14),

              OutlinedButton.icon(
                onPressed: _loading ? null : _submitGoogle,
                style: OutlinedButton.styleFrom(
                  foregroundColor: fg,
                  side: BorderSide(color: muted.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 24),
                label: Text(
                  isEn ? 'Continue with Google' : 'Google ile Devam Et',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
