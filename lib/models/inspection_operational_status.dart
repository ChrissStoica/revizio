import 'package:flutter/material.dart';

/// Operational lifecycle for a concrete [ServiceInspection].
///
/// Independent from temporal [RevisionStatus] (expired / urgent / …).
enum InspectionOperationalStatus {
  toContact,
  contacted,
  scheduled,
  completed,
  cancelled;

  String get dbValue {
    switch (this) {
      case InspectionOperationalStatus.toContact:
        return 'to_contact';
      case InspectionOperationalStatus.contacted:
        return 'contacted';
      case InspectionOperationalStatus.scheduled:
        return 'scheduled';
      case InspectionOperationalStatus.completed:
        return 'completed';
      case InspectionOperationalStatus.cancelled:
        return 'cancelled';
    }
  }

  String get label {
    switch (this) {
      case InspectionOperationalStatus.toContact:
        return 'De contactat';
      case InspectionOperationalStatus.contacted:
        return 'Contactat';
      case InspectionOperationalStatus.scheduled:
        return 'Programat';
      case InspectionOperationalStatus.completed:
        return 'Efectuat';
      case InspectionOperationalStatus.cancelled:
        return 'Anulat';
    }
  }

  Color get color {
    switch (this) {
      case InspectionOperationalStatus.toContact:
        return const Color(0xFF2563EB);
      case InspectionOperationalStatus.contacted:
        return const Color(0xFF7C3AED);
      case InspectionOperationalStatus.scheduled:
        return const Color(0xFF0D9488);
      case InspectionOperationalStatus.completed:
        return const Color(0xFF16A34A);
      case InspectionOperationalStatus.cancelled:
        return const Color(0xFF6B7280);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case InspectionOperationalStatus.toContact:
        return const Color(0xFFDBEAFE);
      case InspectionOperationalStatus.contacted:
        return const Color(0xFFEDE9FE);
      case InspectionOperationalStatus.scheduled:
        return const Color(0xFFCCFBF1);
      case InspectionOperationalStatus.completed:
        return const Color(0xFFDCFCE7);
      case InspectionOperationalStatus.cancelled:
        return const Color(0xFFF3F4F6);
    }
  }

  bool get isOpen =>
      this == InspectionOperationalStatus.toContact ||
      this == InspectionOperationalStatus.contacted ||
      this == InspectionOperationalStatus.scheduled;

  bool get isTerminal =>
      this == InspectionOperationalStatus.completed ||
      this == InspectionOperationalStatus.cancelled;

  static InspectionOperationalStatus fromDb(String? value) {
    switch (value) {
      case 'to_contact':
        return InspectionOperationalStatus.toContact;
      case 'contacted':
        return InspectionOperationalStatus.contacted;
      case 'scheduled':
        return InspectionOperationalStatus.scheduled;
      case 'completed':
        return InspectionOperationalStatus.completed;
      case 'cancelled':
        return InspectionOperationalStatus.cancelled;
      // Legacy operational_status values from service_revisions
      case 'in_progress':
        return InspectionOperationalStatus.contacted;
      default:
        return InspectionOperationalStatus.toContact;
    }
  }
}
