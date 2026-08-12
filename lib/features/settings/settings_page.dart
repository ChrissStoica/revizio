import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../navigation/app_router.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final padding = contentPaddingFor(context);

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const PageHeader(
            title: 'Setări',
            subtitle: 'Preferințe firmă și configurări (placeholder demo).',
          ),
          const SizedBox(height: 24),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Profil firmă',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'În versiunea următoare vei putea configura numele firmei, '
                  'notificările și tipurile de servicii.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Notificări email (demo)'),
                  subtitle: const Text('Dezactivat în MVP – fără backend'),
                  value: false,
                  onChanged: null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reminder cu 7 zile înainte'),
                  subtitle: const Text('Pregătit pentru integrare ulterioară'),
                  value: true,
                  onChanged: null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
