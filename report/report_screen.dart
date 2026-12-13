import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';

/// Tab Lapor: pilih jenis laporan.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lapor')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Mau lapor apa?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          _TypeCard(
            icon: Icons.search_off_rounded,
            color: AppColors.seaBreeze,
            title: 'Barang Hilang',
            subtitle: 'Barangmu hilang dan kamu ingin orang lain tahu.',
            onTap: () => context.push('/new-report/lost'),
          ),
          const SizedBox(height: 12),
          _TypeCard(
            icon: Icons.inventory_2_rounded,
            color: AppColors.creamGelato,
            title: 'Barang Ditemukan',
            subtitle: 'Kamu nemu barang dan ingin mengembalikannya.',
            onTap: () => context.push('/new-report/found'),
          ),
          const SizedBox(height: 24),
          const AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.tips_and_updates_rounded, color: AppColors.citrusZest),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Tips: foto yang jelas dan lokasi yang spesifik bikin barang lebih cepat ketemu.',
                    style: TextStyle(height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: color,
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(150),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.glassBorder),
            ),
            child: Icon(icon, size: 32, color: AppColors.ink),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(fontWeight: FontWeight.w500, height: 1.35)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
