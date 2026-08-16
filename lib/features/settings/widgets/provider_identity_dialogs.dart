import 'package:flutter/material.dart';

import '../../../core/provider_identity/provider_publish_readiness.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/provider_service_offering.dart';
import '../../../models/service_type.dart';

class ProviderServiceFormResult {
  const ProviderServiceFormResult({
    required this.title,
    required this.pricingMode,
    this.serviceTypeId,
    this.description = '',
    this.active = true,
    this.priceAmount,
    this.currency = 'RON',
  });

  final String title;
  final String? serviceTypeId;
  final String description;
  final bool active;
  final ProviderPricingMode pricingMode;
  final double? priceAmount;
  final String currency;
}

class ProviderServiceFormDialog extends StatefulWidget {
  const ProviderServiceFormDialog({
    super.key,
    this.initial,
    this.serviceTypes = const [],
  });

  final ProviderServiceOffering? initial;
  final List<ServiceType> serviceTypes;

  @override
  State<ProviderServiceFormDialog> createState() =>
      _ProviderServiceFormDialogState();
}

class _ProviderServiceFormDialogState extends State<ProviderServiceFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late ProviderPricingMode _mode;
  late bool _active;
  String? _serviceTypeId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _description = TextEditingController(text: initial?.description ?? '');
    _price = TextEditingController(
      text: initial?.priceAmount?.toString() ?? '',
    );
    _mode = initial?.pricingMode ?? ProviderPricingMode.quote;
    _active = initial?.active ?? true;
    _serviceTypeId = initial?.serviceTypeId;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  void _onServiceTypeChanged(String? id) {
    setState(() {
      _serviceTypeId = id;
      if (id != null && _title.text.trim().isEmpty) {
        for (final t in widget.serviceTypes) {
          if (t.id == id) {
            _title.text = t.name;
            break;
          }
        }
      }
    });
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Titlul serviciului este obligatoriu.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    double? amount;
    final raw = _price.text.trim();
    if (raw.isNotEmpty) {
      amount = double.tryParse(raw.replaceAll(',', '.'));
      if (amount == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Preț invalid.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }
    if (!_mode.isValidPrice(amount)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completează prețul pentru acest tip de tarifare.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.pop(
      context,
      ProviderServiceFormResult(
        title: title,
        serviceTypeId: _serviceTypeId,
        description: _description.text.trim(),
        active: _active,
        pricingMode: _mode,
        priceAmount: amount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeTypes =
        widget.serviceTypes.where((t) => t.active).toList(growable: false);

    return AlertDialog(
      title: Text(
        widget.initial == null ? 'Serviciu oferit' : 'Editează serviciul',
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (activeTypes.isNotEmpty)
                DropdownButtonFormField<String?>(
                  // ignore: deprecated_member_use
                  value: _serviceTypeId,
                  decoration: const InputDecoration(
                    labelText: 'Tip din catalog (opțional)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('— fără legătură —'),
                    ),
                    for (final t in activeTypes)
                      DropdownMenuItem<String?>(
                        value: t.id,
                        child: Text(t.name),
                      ),
                  ],
                  onChanged: _onServiceTypeChanged,
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Titlu ofertă *',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Descriere',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ProviderPricingMode>(
                // ignore: deprecated_member_use
                value: _mode,
                decoration: const InputDecoration(labelText: 'Mod tarifare'),
                items: [
                  for (final m in ProviderPricingMode.values)
                    DropdownMenuItem(value: m, child: Text(m.labelRo)),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _mode = v);
                },
              ),
              if (_mode != ProviderPricingMode.quote) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Preț (RON) *',
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Activ'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Salvează'),
        ),
      ],
    );
  }
}

class ProviderCoverageFormDialog extends StatefulWidget {
  const ProviderCoverageFormDialog({super.key});

  @override
  State<ProviderCoverageFormDialog> createState() =>
      _ProviderCoverageFormDialogState();
}

class _ProviderCoverageFormDialogState
    extends State<ProviderCoverageFormDialog> {
  final _city = TextEditingController();
  final _county = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _city.dispose();
    _county.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    if (_city.text.trim().isEmpty && _county.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completează orașul sau județul.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.pop(context, {
      'city': _city.text.trim(),
      'county': _county.text.trim(),
      'notes': _notes.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Zonă de acoperire'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _city,
              decoration: const InputDecoration(labelText: 'Oraș'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _county,
              decoration: const InputDecoration(labelText: 'Județ / regiune'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Note'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Fără GPS — doar etichete text pentru potriviri viitoare.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anulează'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Adaugă'),
        ),
      ],
    );
  }
}
