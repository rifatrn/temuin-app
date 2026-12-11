import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import 'auth_providers.dart';
import 'auth_repository.dart';
import 'preference_chips.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  UserPreference _preference = UserPreference.both;
  bool _loading = false;
  bool _obscure = true;

  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _emailOk =>
      _emailRegex.hasMatch(_email.text.trim()) &&
      AppConfig.isEmailAllowed(_email.text);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
            preference: _preference,
          );
      messenger.showSnackBar(const SnackBar(
        content: Text('Akun berhasil dibuat. Selamat datang di TemuIn.'),
      ));
      // Router otomatis memindahkan ke /home.
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(authErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FadeSlideIn(child: AppLogo(withWordmark: false, width: 84)),
                const SizedBox(height: 16),
                const FadeSlideIn(
                  delay: Duration(milliseconds: 80),
                  child: Text('Buat akun',
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 6),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 140),
                  child: Text(
                    'Khusus mahasiswa UNESA dengan email ${AppConfig.domainHint}.',
                    style: const TextStyle(height: 1.4),
                  ),
                ),
                const SizedBox(height: 24),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 180),
                  child: GlassContainer(
                    radius: 28,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 200),
                          child: TextFormField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(labelText: 'Nama tampilan'),
                            validator: (v) {
                              if (v == null || v.trim().length < 2) {
                                return 'Isi nama minimal 2 huruf';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 260),
                          child: TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Email mahasiswa',
                              hintText: 'nim${AppConfig.domainHint}',
                              helperText: 'Hanya ${AppConfig.domainHint} yang diterima',
                              suffixIcon: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(scale: anim, child: child),
                                child: _emailOk
                                    ? const Icon(Icons.check_circle_rounded,
                                        key: ValueKey('ok'), color: AppColors.doneFg)
                                    : const SizedBox.shrink(key: ValueKey('none')),
                              ),
                            ),
                            validator: (v) {
                              final value = v?.trim() ?? '';
                              if (!_emailRegex.hasMatch(value)) {
                                return 'Format email belum benar';
                              }
                              if (!AppConfig.isEmailAllowed(value)) {
                                return 'Hanya email ${AppConfig.domainHint} yang bisa mendaftar';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 320),
                          child: TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              helperText: 'Minimal 8 karakter',
                              suffixIcon: IconButton(
                                icon: Icon(_obscure
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.length < 8) {
                                return 'Password minimal 8 karakter';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 380),
                          child: TextFormField(
                            controller: _confirm,
                            obscureText: _obscure,
                            decoration:
                                const InputDecoration(labelText: 'Ulangi password'),
                            validator: (v) {
                              if (v != _password.text) return 'Password tidak sama';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 24),
                        const FadeSlideIn(
                          delay: Duration(milliseconds: 440),
                          child: Text('Kamu lagi butuh apa?',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(height: 4),
                        const FadeSlideIn(
                          delay: Duration(milliseconds: 460),
                          child: Text(
                            'Cuma untuk menyesuaikan tampilan. Semua fitur tetap bisa dipakai.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 500),
                          child: PreferenceChips(
                            selected: _preference,
                            onChanged: (p) => setState(() => _preference = p),
                          ),
                        ),
                        const SizedBox(height: 28),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 560),
                          child: PrimaryButton(
                              label: 'Daftar', loading: _loading, onPressed: _submit),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => context.pushReplacement('/login'),
                    child: const Text('Sudah punya akun? Masuk'),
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
