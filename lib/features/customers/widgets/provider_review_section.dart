import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/service_requests/service_request_status.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/trust/provider_trust.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../models/provider_review.dart';
import '../../../models/service_request.dart';
import '../../../models/tracked_service.dart';
import '../../../providers/auth_providers.dart';
import '../../../providers/provider_trust_providers.dart';
import '../../../providers/service_requests_providers.dart';
import '../../../providers/workspace_providers.dart';

/// Beneficiary reviews for completed service requests on this obligation.
class ProviderReviewSection extends ConsumerWidget {
  const ProviderReviewSection({super.key, required this.service});

  final TrackedService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);
    final company = ref.watch(currentCompanyProvider).value;
    final beneficiary = ref.watch(isBeneficiaryWorkspaceProvider);
    final requests = ref.watch(serviceRequestsProvider);
    final trust = ref.watch(providerTrustProvider);

    final show = service.isOwnObligation &&
        (company?.isBeneficiary ?? false) &&
        (beneficiary || service.isOwnObligation);
    if (!show) return const SizedBox.shrink();

    if (!cloud) {
      return const SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Evaluări',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            Text(
              'Disponibil doar în modul cloud.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final completed = requests.items
        .where(
          (r) =>
              r.trackedServiceId == service.id &&
              r.status == ServiceRequestStatus.completed &&
              r.beneficiaryCompanyId == company!.id,
        )
        .toList(growable: false);

    if (completed.isEmpty) {
      return const SizedBox.shrink();
    }

    final dateFmt = DateFormat('dd.MM.yyyy');

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Evaluări',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Poți evalua un prestator doar după o cerere finalizată.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          ...completed.map((req) {
            final existing = reviewForRequest(
              reviews: trust.reviews,
              serviceRequestId: req.id,
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    req.serviceTitle.isEmpty ? 'Serviciu' : req.serviceTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Finalizat ${req.completedAt != null ? dateFmt.format(req.completedAt!.toLocal()) : ''}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (existing != null) ...[
                    Text('Nota ta: ${existing.overallRating}/5'),
                    if (existing.commentText.isNotEmpty)
                      Text(existing.commentText),
                    TextButton(
                      onPressed: trust.saving
                          ? null
                          : () => _openDialog(
                                context,
                                ref,
                                request: req,
                                existing: existing,
                              ),
                      child: const Text('Editează evaluarea'),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: trust.saving
                          ? null
                          : () => _openDialog(context, ref, request: req),
                      icon: const Icon(Icons.star_outline),
                      label: const Text('Evaluează prestatorul'),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _openDialog(
    BuildContext context,
    WidgetRef ref, {
    required ServiceRequest request,
    ProviderReview? existing,
  }) async {
    final result = await showDialog<({int rating, String comment})>(
      context: context,
      builder: (context) => _ReviewDialog(
        initialRating: existing?.overallRating ?? 5,
        initialComment: existing?.commentText ?? '',
      ),
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await ref.read(providerTrustProvider.notifier).createReview(
              serviceRequestId: request.id,
              overallRating: result.rating,
              commentText: result.comment,
            );
      } else {
        await ref.read(providerTrustProvider.notifier).updateReview(
              reviewId: existing.id,
              overallRating: result.rating,
              commentText: result.comment,
            );
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Evaluarea a fost salvată.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.initialRating,
    required this.initialComment,
  });

  final int initialRating;
  final String initialComment;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late int _rating;
  late final TextEditingController _comment;

  @override
  void initState() {
    super.initState();
    _rating = isValidOverallRating(widget.initialRating)
        ? widget.initialRating
        : 5;
    _comment = TextEditingController(text: widget.initialComment);
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Evaluează prestatorul'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nota reflectă lucrul finalizat prin Revizio.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(
                      i <= _rating ? Icons.star : Icons.star_border,
                      color: AppColors.primaryLight,
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _comment,
              maxLength: 2000,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Comentariu (opțional)',
              ),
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
          onPressed: () => Navigator.pop(
            context,
            (rating: _rating, comment: _comment.text.trim()),
          ),
          child: const Text('Salvează'),
        ),
      ],
    );
  }
}
