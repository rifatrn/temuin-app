import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity).toDouble(),
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Spacer(),
                    const Center(
                      child: FadeSlideIn(
                        offset: 26,
                        duration: Duration(milliseconds: 700),
                        child: Floating(child: AppLogo(width: 190)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 200),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Barang hilang di kampus?',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2),
                          ),
                          ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (rect) =>
                                AppColors.heroGradient.createShader(rect),
                            child: const Text(
                              'Tenang, ada TemuIn.',
                              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 300),
                      child: Text(
                        AppConfig.tagline,
                        style: TextStyle(
                          color: AppColors.amalfiTile,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 400),
                      child: GlassContainer(
                        radius: 26,
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                        child: const Column(
                          children: [
                            _Point(
                              icon: Icons.edit_note_rounded,
                              text: 'Lapor barang hilang atau temuan dalam hitungan menit.',
                            ),
                            _Point(
                              icon: Icons.verified_user_rounded,
                              text: 'Klaim dicek lewat ciri khusus yang cuma pemilik tahu.',
                            ),
                            _Point(
                              icon: Icons.volunteer_activism_rounded,
                              text: 'Atur serah terima lewat chat, sampai barang kembali.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 700),
                      child: PrimaryButton(
                        label: 'Daftar sekarang',
                        onPressed: () => context.push('/register'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 780),
                      child: SecondaryButton(
                        label: 'Sudah punya akun? Masuk',
                        onPressed: () => context.push('/login'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 860),
                      child: Center(
                        child: Text(
                          'Khusus mahasiswa UNESA. Proyek mahasiswa, bukan aplikasi resmi UNESA.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFDCEBFF), Color(0xFFE9E3FF)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 22, color: AppColors.amalfiTile),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(text, style: const TextStyle(height: 1.4, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }
}
