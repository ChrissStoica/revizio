# Supabase — Revizio

Configurare Flutter, schema SQL, RLS și autentificare.

## Variabile necesare

| Variabilă | Descriere | Unde o găsești |
|---|---|---|
| `SUPABASE_URL` | URL proiect (`https://xxxx.supabase.co`) | Dashboard → Project Settings → API |
| `SUPABASE_ANON_KEY` | Cheia **anon / public** (publishable) | Dashboard → Project Settings → API |

**Nu folosi `service_role` în aplicația Flutter.**

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

Dacă variabilele lipsesc, aplicația pornește în **mod local** (SharedPreferences, fără gate de login) — util pentru develop/test.

## Migrations

1. `supabase/migrations/20260812060000_initial_schema.sql` — tabele + RLS de bază  
2. `supabase/migrations/20260812070000_auth_onboarding.sql` — onboarding auth + hardening RLS  

Aplică **ambele**, în ordine, în SQL Editor (sau `supabase db push`).

## Autentificare

### Flux register

1. Flutter apelează `signUp` cu metadata `full_name` + `company_name`.
2. Trigger-ul `on_auth_user_created` pe `auth.users` creează atomic:
   - rând în `companies`
   - profil în `profiles` cu `role = admin`, legat de user + company
3. Dacă sesiunea există imediat → user intră în app.
4. Dacă e nevoie de confirmare email → mesaj de verificare; la primul login profilul există deja.
5. Fallback RPC: `complete_onboarding(full_name, company_name)` dacă profilul lipsește.

### Session

- `Supabase.initialize` restaurează sesiunea din storage.
- `GoRouter` ascultă `onAuthStateChange`:
  - neautentificat → `/login`
  - autentificat pe rute auth → `/`

### Logout

- `auth.signOut()` din Setări sau sidebar.
- Router trimite automat la Login.

### Reset password

- `resetPasswordForEmail(email)`.
- Nu există încă ecran in-app pentru setarea parolei noi din deep link.

## Pași manuali în Dashboard

1. Creează proiectul Supabase și copiază URL + anon key.  
2. Rulează ambele migrations.  
3. **Authentication → Providers → Email** activ.  
4. Decide dacă **Confirm email** e On/Off:
   - Off → login imediat după register (comod la dev).
   - On → user trebuie să confirme emailul.  
5. **Authentication → URL Configuration**:
   - Site URL (ex. `http://localhost:3000` sau URL-ul app)
   - Redirect URLs pentru reset password (ex. `io.supabase.flutter://reset-callback/` sau URL-ul tău)  
6. Verifică RLS On pe tabele.  
7. Rulează app-ul cu `--dart-define=...`.

## Ce nu e inclus încă

Migrare clienți/revizii în cloud, deep-link reset UI, invitații, roluri UI, Storage, plăți.
