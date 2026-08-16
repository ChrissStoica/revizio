/// Marketplace text normalize (mirrors SQL normalize_marketplace_text).
library;

String normalizeMarketplaceText(String? input) {
  final raw = (input ?? '').trim().toLowerCase();
  if (raw.isEmpty) return '';
  const from = 'ăâîșțáàäéèëíìóòöúùüÿç';
  const to = 'aaistaaeeeiioouuyc';
  final buffer = StringBuffer();
  for (final rune in raw.runes) {
    final ch = String.fromCharCode(rune);
    final idx = from.indexOf(ch);
    if (idx >= 0) {
      buffer.write(to[idx]);
    } else {
      buffer.write(ch);
    }
  }
  return buffer.toString();
}

/// True if [haystack] contains [needle] after normalize (empty needle = match all).
bool marketplaceTextContains(String? haystack, String? needle) {
  final n = normalizeMarketplaceText(needle);
  if (n.isEmpty) return true;
  return normalizeMarketplaceText(haystack).contains(n);
}

/// Service matching must never compare tenant-local service type IDs.
bool marketplaceOfferingMatchesServiceNeed({
  required String offeringTitle,
  String offeringDescription = '',
  String? serviceNeedQuery,
}) {
  final q = normalizeMarketplaceText(serviceNeedQuery);
  if (q.isEmpty) return true;
  return marketplaceTextContains(offeringTitle, q) ||
      marketplaceTextContains(offeringDescription, q);
}
