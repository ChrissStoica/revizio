import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../navigation/app_router.dart';
import '../../navigation/app_shell.dart';
import '../../providers/auth_providers.dart';
import '../../providers/locations_providers.dart';
import '../../providers/service_types_providers.dart';
import 'widgets/company_capabilities_settings_section.dart';
import 'widgets/locations_settings_section.dart';
import 'widgets/service_types_settings_section.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = contentPaddingFor(context);
    final cloud = ref.watch(supabaseConfiguredProvider);
    final profile = ref.watch(currentProfileProvider).value;
    final company = ref.watch(currentCompanyProvider).value;
    final user = ref.watch(currentUserProvider);

    ref.listen(serviceTypesProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(serviceTypesProvider.notifier).clearError();
      }
    });

    ref.listen(locationsProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.errorMessage!),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(locationsProvider.notifier).clearError();
      }
    });

    return ColoredBox(
      color: AppColors.surface,
      child: ListView(
        padding: EdgeInsets.all(padding),
        children: [
          const PageHeader(
            title: 'Setări',
            subtitle: 'Cont, firmă, locații și tipuri de servicii.',
          ),
          const SizedBox(height: 24),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cont',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (!cloud)
                  const Text(
                    'Modul local: Supabase nu este configurat. '
                    'Autentificarea cloud este dezactivată.',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                else ...[
                  _InfoLine(
                    label: 'Nume',
                    value: profile?.fullName ?? '—',
                  ),
                  _InfoLine(
                    label: 'Email',
                    value: user?.email ?? '—',
                  ),
                  _InfoLine(
                    label: 'Rol',
                    value: profile?.role.dbValue ?? '—',
                  ),
                  _InfoLine(
                    label: 'Firmă',
                    value: company?.name ?? '—',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () async {
                      await performLogout(ref);
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Deconectare'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const CompanyCapabilitiesSettingsSection(),
          const SizedBox(height: 16),
          const LocationsSettingsSection(),
          const SizedBox(height: 16),
          const ServiceTypesSettingsSection(),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Preferințe',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Notificările vor fi disponibile în etapele următoare.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Notificări email'),
                  subtitle: const Text('Indisponibil momentan'),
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

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
