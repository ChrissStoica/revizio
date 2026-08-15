/// Maps backend / network failures to short Romanian user-facing messages.
String mapAuthErrorToMessage(Object error) => mapAppErrorToMessage(error);

String mapAppErrorToMessage(Object error) {
  if (error is StateError) {
    final msg = error.message;
    if (msg.contains('Dezactivează') || msg.contains('Profilul')) {
      return msg;
    }
  }

  final raw = error.toString().toLowerCase();

  if (raw.contains('email_provider_disabled') ||
      raw.contains('email signups are disabled') ||
      raw.contains('signup is disabled') ||
      raw.contains('signups not allowed')) {
    return 'Înregistrarea pe email este dezactivată în Supabase. Activează Email signups.';
  }
  if (raw.contains('invalid login credentials') ||
      raw.contains('invalid_credentials')) {
    return 'Email sau parolă incorrectă.';
  }
  if (raw.contains('email not confirmed') ||
      raw.contains('email_not_confirmed')) {
    return 'Confirmă adresa de email înainte de autentificare.';
  }
  if (raw.contains('user_already_exists') ||
      raw.contains('user already registered') ||
      raw.contains('already been registered') ||
      raw.contains('already registered')) {
    return 'Există deja un cont cu acest email. Folosește Autentifică-te.';
  }
  if (raw.contains('password') &&
      (raw.contains('weak') ||
          raw.contains('at least') ||
          raw.contains('least 6') ||
          raw.contains('least 8'))) {
    return 'Parola nu respectă cerințele de securitate.';
  }
  if (raw.contains('rate limit') || raw.contains('too many')) {
    return 'Prea multe încercări. Încearcă din nou mai târziu.';
  }
  if (raw.contains('network') ||
      raw.contains('socket') ||
      raw.contains('failed host lookup') ||
      raw.contains('connection') ||
      raw.contains('clientexception') ||
      raw.contains('xmlhttprequest')) {
    return 'Nu s-a putut contacta serverul. Verifică conexiunea.';
  }
  if (raw.contains('company name is required') ||
      raw.contains('full name is required')) {
    return 'Completează toate câmpurile obligatorii.';
  }
  if (raw.contains('row-level security') ||
      raw.contains('violates row-level security') ||
      raw.contains('permission denied') ||
      raw.contains('42501')) {
    return 'Nu ai permisiunea pentru această operație.';
  }
  if (raw.contains('foreign key') || raw.contains('23503')) {
    return 'Datele selectate nu sunt valide sau nu mai există.';
  }
  if (raw.contains('duplicate') ||
      raw.contains('unique') ||
      raw.contains('23505')) {
    return 'Există deja o înregistrare similară.';
  }
  if (raw.contains('migration')) {
    return 'Migrarea datelor locale a eșuat. Încearcă din nou.';
  }

  return 'A apărut o eroare. Încearcă din nou.';
}
