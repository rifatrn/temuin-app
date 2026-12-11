import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../constants/enums.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import 'app_widgets.dart';

BadgeKind reportStatusKind(ReportStatus s) => switch (s) {
      ReportStatus.active => BadgeKind.active,
      ReportStatus.underClaim => BadgeKind.waiting,
      ReportStatus.returnProcess => BadgeKind.waiting,
      ReportStatus.completed => BadgeKind.done,
      ReportStatus.closed => BadgeKind.neutral,
    };

BadgeKind claimStatusKind(ClaimStatus s) => switch (s) {
      ClaimStatus.pending => BadgeKind.waiting,
      ClaimStatus.needMoreInfo => BadgeKind.waiting,
      ClaimStatus.approved => BadgeKind.done,
      ClaimStatus.completed => BadgeKind.done,
      ClaimStatus.rejected => BadgeKind.rejected,
      ClaimStatus.cancelled => BadgeKind.neutral,
    };

class TypeBadge extends StatelessWidget {
  const TypeBadge(this.type, {super.key});

  final ReportType type;

  @override
  Widget build(BuildContext context) {
    final isLost = type == ReportType.lost;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isLost ? AppColors.seaBreeze : AppColors.creamGelato,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLost ? Icons.search_off_rounded : Icons.inventory_2_rounded,
            size: 13,
            color: AppColors.ink,
          ),
          const SizedBox(width: 4),
          Text(
            isLost ? 'Hilang' : 'Ditemukan',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class ReportThumb extends StatelessWidget {
  const ReportThumb({super.key, required this.report, this.size = 84});

  final Report report;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: size,
        height: size,
        child: report.photos.isNotEmpty
            ? Image.memory(report.photos.first, fit: BoxFit.cover)
            : Container(
                color: AppColors.seaBreezeTint,
                child: Icon(
                  report.category.icon,
                  size: size * 0.42,
                  color: AppColors.amalfiTile,
                ),
              ),
      ),
    );
  }
}

class ReportCard extends StatelessWidget {
  const ReportCard({super.key, required this.report, this.onTap});

  final Report report;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReportThumb(report: report),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    TypeBadge(report.type),
                    StatusBadge(
                      label: report.status.label,
                      kind: reportStatusKind(report.status),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  report.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.place_rounded, size: 14, color: AppColors.inkSoft),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        report.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  timeAgo(report.createdAt),
                  style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ClaimTile extends StatelessWidget {
  const ClaimTile({
    super.key,
    required this.claim,
    required this.asFinder,
    required this.onTap,
  });

  final Claim claim;
  final bool asFinder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  claim.reportTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: claim.status.label,
                kind: claimStatusKind(claim.status),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            asFinder
                ? 'Diajukan oleh ${claim.claimantName}'
                : 'Laporan dari ${claim.reportOwnerName}',
            style: const TextStyle(color: AppColors.inkSoft),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 14, color: AppColors.inkSoft),
              const SizedBox(width: 4),
              Text(
                timeAgo(claim.updatedAt),
                style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
              ),
              const Spacer(),
              if (claim.chatActive) ...[
                const Icon(Icons.chat_bubble_rounded, size: 14, color: AppColors.amalfiTile),
                const SizedBox(width: 4),
                const Text(
                  'Chat tersedia',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.amalfiTile,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
