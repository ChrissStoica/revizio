import 'package:flutter/material.dart';

enum RevisionStatus {
  expired,
  urgent,
  soon,
  upcoming,
  active;

  String get label {
    switch (this) {
      case RevisionStatus.expired:
        return 'Expirat';
      case RevisionStatus.urgent:
        return 'Urgent';
      case RevisionStatus.soon:
        return 'În curând';
      case RevisionStatus.upcoming:
        return 'Programare recomandată';
      case RevisionStatus.active:
        return 'Activ';
    }
  }

  Color get color {
    switch (this) {
      case RevisionStatus.expired:
        return const Color(0xFFDC2626);
      case RevisionStatus.urgent:
        return const Color(0xFFEA580C);
      case RevisionStatus.soon:
        return const Color(0xFFD97706);
      case RevisionStatus.upcoming:
        return const Color(0xFFCA8A04);
      case RevisionStatus.active:
        return const Color(0xFF16A34A);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case RevisionStatus.expired:
        return const Color(0xFFFEE2E2);
      case RevisionStatus.urgent:
        return const Color(0xFFFFEDD5);
      case RevisionStatus.soon:
        return const Color(0xFFFEF3C7);
      case RevisionStatus.upcoming:
        return const Color(0xFFFEF9C3);
      case RevisionStatus.active:
        return const Color(0xFFDCFCE7);
    }
  }
}

RevisionStatus statusFromDaysRemaining(int daysRemaining) {
  if (daysRemaining < 0) return RevisionStatus.expired;
  if (daysRemaining <= 7) return RevisionStatus.urgent;
  if (daysRemaining <= 30) return RevisionStatus.soon;
  if (daysRemaining <= 90) return RevisionStatus.upcoming;
  return RevisionStatus.active;
}

int daysRemainingUntil(DateTime nextInspectionDate, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final startOfToday = DateTime(today.year, today.month, today.day);
  final startOfNext = DateTime(
    nextInspectionDate.year,
    nextInspectionDate.month,
    nextInspectionDate.day,
  );
  return startOfNext.difference(startOfToday).inDays;
}

RevisionStatus statusForDate(DateTime nextInspectionDate, {DateTime? now}) {
  return statusFromDaysRemaining(
    daysRemainingUntil(nextInspectionDate, now: now),
  );
}
