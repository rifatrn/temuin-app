import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../constants/enums.dart';
import '../theme/app_colors.dart';

enum _Step { done, current, todo, failed }

class ClaimTimeline extends StatelessWidget {
  const ClaimTimeline({super.key, required this.claim});

  final Claim claim;

  List<(String, _Step)> _steps() {
    switch (claim.status) {
      case ClaimStatus.pending:
        return const [
          ('Klaim diajukan', _Step.done),
          ('Menunggu review penemu', _Step.current),
          ('Disetujui', _Step.todo),
          ('Serah terima', _Step.todo),
        ];
      case ClaimStatus.needMoreInfo:
        return const [
          ('Klaim diajukan', _Step.done),
          ('Penemu meminta info tambahan', _Step.current),
          ('Disetujui', _Step.todo),
          ('Serah terima', _Step.todo),
        ];
      case ClaimStatus.approved:
        return const [
          ('Klaim diajukan', _Step.done),
          ('Review selesai', _Step.done),
          ('Disetujui', _Step.done),
          ('Serah terima berlangsung', _Step.current),
        ];
      case ClaimStatus.completed:
        return const [
          ('Klaim diajukan', _Step.done),
          ('Review selesai', _Step.done),
          ('Disetujui', _Step.done),
          ('Barang sudah kembali', _Step.done),
        ];
      case ClaimStatus.rejected:
        return const [
          ('Klaim diajukan', _Step.done),
          ('Klaim ditolak', _Step.failed),
        ];
      case ClaimStatus.cancelled:
        return const [
          ('Klaim diajukan', _Step.done),
          ('Klaim dibatalkan', _Step.failed),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps();
    return Column(
      children: [
        for (final (label, step) in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(
                  switch (step) {
                    _Step.done => Icons.check_circle_rounded,
                    _Step.current => Icons.radio_button_checked_rounded,
                    _Step.todo => Icons.radio_button_unchecked_rounded,
                    _Step.failed => Icons.cancel_rounded,
                  },
                  size: 22,
                  color: switch (step) {
                    _Step.done => AppColors.doneFg,
                    _Step.current => AppColors.amalfiTile,
                    _Step.todo => AppColors.outline,
                    _Step.failed => AppColors.danger,
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight:
                          step == _Step.current ? FontWeight.w800 : FontWeight.w600,
                      color: step == _Step.todo ? AppColors.inkSoft : AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
