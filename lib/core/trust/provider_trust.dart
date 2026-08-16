/// Trust / review helpers (M8).
library;

bool isValidOverallRating(int rating) => rating >= 1 && rating <= 5;

String sanitizeReviewComment(String? raw, {int maxLen = 2000}) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.length <= maxLen) return trimmed;
  return trimmed.substring(0, maxLen);
}

/// Eligibility is based on completed ServiceRequest status (M6 semantics).
bool isServiceRequestReviewEligible({
  required String requestStatus,
  required String beneficiaryCompanyId,
  required String providerCompanyId,
  required String callerCompanyId,
  required bool hasExistingReview,
}) {
  if (hasExistingReview) return false;
  if (requestStatus != 'completed') return false;
  if (callerCompanyId != beneficiaryCompanyId) return false;
  if (beneficiaryCompanyId == providerCompanyId) return false;
  return true;
}

double? averageRating(Iterable<int> ratings) {
  final list = ratings.toList();
  if (list.isEmpty) return null;
  final sum = list.fold<int>(0, (a, b) => a + b);
  return (sum / list.length * 100).roundToDouble() / 100;
}

String trustSummaryLabel({required int reviewCount, double? averageRating}) {
  if (reviewCount <= 0 || averageRating == null) {
    return 'Fără evaluări încă';
  }
  final avg = averageRating.toStringAsFixed(
    averageRating == averageRating.roundToDouble() ? 1 : 2,
  );
  final noun = reviewCount == 1 ? 'evaluare' : 'evaluări';
  return '$avg · $reviewCount $noun';
}
