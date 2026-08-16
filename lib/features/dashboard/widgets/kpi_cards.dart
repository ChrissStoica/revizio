import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class KpiCards extends StatelessWidget {
  const KpiCards({
    super.key,
    required this.expired,
    required this.dueIn7Days,
    required this.dueIn30Days,
    required this.activeCustomers,
    this.fourthLabel = 'Clienți activi',
  });

  final int expired;
  final int dueIn7Days;
  final int dueIn30Days;
  final int activeCustomers;
  final String fourthLabel;

  @override
  Widget build(BuildContext context) {
    final items = [
      _KpiData(
        label: 'Expirate',
        value: expired,
        color: AppColors.kpiExpired,
        icon: Icons.warning_amber_rounded,
      ),
      _KpiData(
        label: 'Expiră în 7 zile',
        value: dueIn7Days,
        color: AppColors.kpiUrgent,
        icon: Icons.schedule,
      ),
      _KpiData(
        label: 'Expiră în 30 zile',
        value: dueIn30Days,
        color: AppColors.kpiSoon,
        icon: Icons.event_note_outlined,
      ),
      _KpiData(
        label: fourthLabel,
        value: activeCustomers,
        color: AppColors.kpiActive,
        icon: Icons.business_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int columns;
        if (width >= 1100) {
          columns = 4;
        } else if (width >= 700) {
          columns = 2;
        } else {
          columns = 1;
        }

        final gap = 16.0;
        final itemWidth = (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: itemWidth,
                child: _KpiCard(data: item),
              ),
          ],
        );
      },
    );
  }
}

class _KpiData {
  const _KpiData({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final int value;
  final Color color;
  final IconData icon;
}

class _KpiCard extends StatefulWidget {
  const _KpiCard({required this.data});

  final _KpiData data;

  @override
  State<_KpiCard> createState() => _KpiCardState();
}

class _KpiCardState extends State<_KpiCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered ? data.color.withValues(alpha: 0.35) : AppColors.border,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: data.color.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: data.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(data.icon, color: data.color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.label,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${data.value}',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: data.color,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
