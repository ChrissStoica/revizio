/// Maps Supabase / Auth failures to short Romanian user-facing messages.
String mapAuthErrorToMessage(Object error) {
  final raw = error.toString().toLowerCase();

  if (raw.contains('invalid login credentials') ||
      raw.contains('invalid_credentials')) {
    return 'Email sau parolă incorrectă.';
  }
  if (raw.contains('email not confirmed') ||
      raw.contains('email_not_confirmed')) {
    return 'Confirmă adresa de email înainte de autentificare.';
  }
  if (raw.contains('user already registered') ||
      raw.contains('already been registered') ||
      raw.contains('already registered')) {
    return 'Există deja un cont cu acest email.';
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
      raw.contains('connection')) {
    return 'Nu s-a putut contacta serverul. Verifică conexiunea.';
  }
  if (raw.contains('company name is required') ||
      raw.contains('full name is required')) {
    return 'Completează toate câmpurile obligatorii.';
  }

  return 'A apărut o eroare. Încearcă din nou.';
}
