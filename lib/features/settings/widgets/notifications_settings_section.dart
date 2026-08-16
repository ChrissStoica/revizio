import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/notification_preferences.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/notification_providers.dart';

class NotificationsSettingsSection extends ConsumerStatefulWidget {
  const NotificationsSettingsSection({super.key});

  @override
  ConsumerState<NotificationsSettingsSection> createState() =>
      _NotificationsSettingsSectionState();
}

class _NotificationsSettingsSectionState
    extends ConsumerState<NotificationsSettingsSection> {
  NotificationPreferences? _draft;
  var _saving = false;
  final _leadOverride = TextEditingController();
  final _urgentDays = TextEditingController();

  @override
  void dispose() {
    _leadOverride.dispose();
    _urgentDays.dispose();
    super.dispose();
  }

  void _syncControllers(NotificationPreferences prefs) {
    _urgentDays.text = '${prefs.urgentDays}';
    _leadOverride.text = prefs.leadDaysOverride?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final asyncPrefs = ref.watch(notificationPreferencesProvider);
    final unread = ref.watch(unreadInAppCountProvider);

    return SectionCard(
      child: asyncPrefs.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Text(
          'Nu am putut încărca preferințele: $e',
          style: const TextStyle(color: AppColors.kpiExpired),
        ),
        data: (prefs) {
          if (prefs == null) {
            return const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notificări',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 8),
                Text(
                  'Disponibil după autentificare.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            );
          }

          final draft = _draft ?? prefs;
          if (_draft == null &&
              (_urgentDays.text.isEmpty ||
                  _urgentDays.text != '${prefs.urgentDays}')) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _syncControllers(prefs);
            });
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Notificări',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                cloud
                    ? 'Alerte pe scadențe deschise (TrackedService → ServiceInspection). '
                        'Emailul necesită configurare server (Resend) — vezi docs/SUPABASE.md.'
                    : 'Mod local: alerte în aplicație din scadențele deschise. '
                        'Emailul cloud nu este disponibil fără Supabase.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Alerte în aplicație'),
                subtitle: Text(
                  unread > 0 ? '$unread necitite' : 'Inbox scadențe',
                ),
                value: draft.inAppEnabled,
                onChanged: _saving
                    ? null
                    : (v) => setState(
                          () => _draft = draft.copyWith(inAppEnabled: v),
                        ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notificări email'),
                subtitle: Text(
                  cloud
                      ? 'Trimise către email-ul firmei (companies.email)'
                      : 'Indisponibil în modul local',
                ),
                value: draft.emailEnabled,
                onChanged: (!cloud || _saving)
                    ? null
                    : (v) => setState(
                          () => _draft = draft.copyWith(emailEnabled: v),
                        ),
              ),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Se apropie scadența'),
                subtitle: const Text(
                  'În fereastra notification_days a serviciului',
                ),
                value: draft.notifyApproaching,
                onChanged: _saving
                    ? null
                    : (v) => setState(
                          () => _draft = draft.copyWith(notifyApproaching: v),
                        ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Urgent'),
                subtitle: const Text('În intervalul zilelor urgente'),
                value: draft.notifyUrgent,
                onChanged: _saving
                    ? null
                    : (v) => setState(
                          () => _draft = draft.copyWith(notifyUrgent: v),
                        ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Expirat'),
                subtitle: const Text('După data scadenței'),
                value: draft.notifyExpired,
                onChanged: _saving
                    ? null
                    : (v) => setState(
                          () => _draft = draft.copyWith(notifyExpired: v),
                        ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _urgentDays,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Zile „urgent”',
                  helperText: 'Implicit 7',
                ),
                onChanged: (_) => setState(() {
                  final days = int.tryParse(_urgentDays.text.trim()) ?? 7;
                  _draft = draft.copyWith(urgentDays: days < 0 ? 0 : days);
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _leadOverride,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Override zile „în curând” (opțional)',
                  helperText:
                      'Gol = folosește notification_days de pe fiecare serviciu',
                ),
                onChanged: (_) => setState(() {
                  final raw = _leadOverride.text.trim();
                  if (raw.isEmpty) {
                    _draft = draft.copyWith(clearLeadDaysOverride: true);
                  } else {
                    final days = int.tryParse(raw);
                    if (days != null) {
                      _draft = draft.copyWith(
                        leadDaysOverride: days < 0 ? 0 : days,
                      );
                    }
                  }
                }),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  FilledButton(
                    onPressed: _saving || _draft == null
                        ? null
                        : () => _save(draft),
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Salvează'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () => context.go('/notifications'),
                    child: const Text('Vezi alertele'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _save(NotificationPreferences draft) async {
    setState(() => _saving = true);
    try {
      final urgent = int.tryParse(_urgentDays.text.trim()) ?? draft.urgentDays;
      final leadRaw = _leadOverride.text.trim();
      final toSave = draft.copyWith(
        urgentDays: urgent < 0 ? 0 : urgent,
        leadDaysOverride: leadRaw.isEmpty ? null : int.tryParse(leadRaw),
        clearLeadDaysOverride: leadRaw.isEmpty,
      );
      await ref.read(notificationPreferencesProvider.notifier).save(toSave);
      if (mounted) {
        setState(() {
          _draft = null;
          _saving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Preferințele de notificări au fost salvate.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Salvare eșuată: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}
