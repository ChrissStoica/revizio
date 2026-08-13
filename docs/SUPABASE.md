# Supabase — Revizio

Configurare Flutter, schema SQL, RLS, autentificare și date business
(clienți / tipuri de servicii / servicii urmărite / inspecții).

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

Dacă variabilele lipsesc, aplicația pornește în **mod local** (SharedPreferences + seed demo, fără gate de login).

---

## Migrations (ordine obligatorie)

Există **4** fișiere în `supabase/migrations/`. Pe un proiect Supabase **nou/gol**, rulează-le în SQL Editor **exact în această ordine**, fiecare fișier integral, așteptând succes înainte de următorul:

| # | Fișier | Ce creează / modifică |
|---|---|---|
| 1 | `20260812060000_initial_schema.sql` | Extensie `pgcrypto`, tabele `companies`, `profiles`, `customers`, `service_types`, **`service_revisions`**, helper-e RLS (`get_my_company_id`), trigger de izolare pe firmă, indexuri și politici RLS multi-tenant |
| 2 | `20260812070000_auth_onboarding.sql` | Onboarding atomic la signup (trigger pe `auth.users` → company + profil admin), RPC `complete_onboarding`, blocare escaladare privilegii pe `profiles`, eliminare policy-uri deschise de insert |
| 3 | `20260812080000_service_types_defaults.sql` | `service_type_id` nullable pe `service_revisions`, seed 5 tipuri default la crearea firmei, RPC `ensure_default_service_types()` pentru firme fără tipuri |
| 4 | `20260813060000_tracked_services_inspections.sql` | Tabele **`tracked_services`** + **`service_inspections`**, RLS, indexuri, trigger-e de izolare; migrare conservatoare din `service_revisions` (tabela legacy rămâne) |

**Important:** migrarea 3/4 presupune schema din migrările anterioare. Dacă rulezi doar migrarea 3 pe o bază goală:

```text
ERROR: 42P01: relation "public.service_revisions" does not exist
```

### Siguranță la rulare manuală

- **Proiect nou/gol:** da — cele 4 migrări, în ordine, sunt sigure.
- **Proiect existent** (deja cu migrările 1–3): rulează **doar migrarea 4**.
- **Re-rulare după succes:** nu pentru `create table` (migrările 1 și 4).

### Dependențe între migrări

```text
1 initial_schema
    → tabele + RLS + get_my_company_id
2 auth_onboarding
    → trigger auth.users + create_company_and_admin_profile
3 service_types_defaults
    → ALTER service_revisions + seed tipuri
4 tracked_services_inspections
    → tracked_services + service_inspections + copy din service_revisions
```

### Migrarea 4 — ce face cu datele existente

Conservatoare, fără ștergerea `service_revisions`:

1. Creează `tracked_services` (un rând per `service_revisions`, **același `id`**).
2. Dacă `last_inspection_date < next_inspection_date`, adaugă o inspecție `completed` pentru ciclul anterior.
3. Adaugă inspecția curentă cu `due_date = next_inspection_date` și status:
   - `cancelled` / `completed` din `operational_status`
   - altfel `contacted` dacă `contacted = true`
   - altfel `to_contact`
4. **Nu** inventează `scheduled_date` din scadență.
5. `notification_days` vine din `service_types.default_notification_days` (fallback 30).

---

## Model: TrackedService + ServiceInspection

### `tracked_services` (serviciu recurent)

Câmpuri: `company_id`, `customer_id`, `service_type_id`, `title`, `location`,
`recurrence_months`, `notification_days`, `notes`, `active`, timestamps.

### `service_inspections` (execuție / istoric)

Câmpuri: `company_id`, `tracked_service_id`, `due_date`, `scheduled_date`,
`completed_date`, `status`, `contacted_at`, `contact_notes`, `notes`, timestamps.

**Status operațional** (`status`):

| DB | UI |
|---|---|
| `to_contact` | De contactat |
| `contacted` | Contactat |
| `scheduled` | Programat |
| `completed` | Efectuat |
| `cancelled` | Anulat |

**Status temporal** (calculat în app pe `due_date`): `expired` / `urgent` / `soon` / `upcoming` / `active`.

Nu se amestecă cele două.

### Flux operațional

```text
to_contact → contacted → scheduled → completed
                                   ↘ creează automat o nouă inspecție to_contact
                                     cu due_date = completed_date + recurrence_months
```

Inspecția veche **rămâne** în istoric (`completed`). Nu se suprascrie.

### RLS

Ambele tabele noi folosesc `company_id = public.get_my_company_id()` pe
select/insert/update/delete. Trigger-ele verifică alinierea cu customer /
tracked_service / service_type.

---

## Pași manuali Dashboard (după SQL)

1. Copiază `SUPABASE_URL` + `SUPABASE_ANON_KEY`
2. Rulează cele **4** migrations, în ordine (sau doar #4 dacă 1–3 există)
3. Authentication → Providers → **Email**
4. Authentication → URL Configuration → Site URL + Redirect URLs
5. Verifică RLS **On** pe tabelele create (inclusiv `tracked_services`, `service_inspections`)
6. `flutter run --dart-define=...`

---

## Autentificare

- Register → firmă + profil admin + tipuri default (migrarea 3).
- GoRouter blochează rutele business fără sesiune (când Supabase e configurat).
- Logout din Setări / sidebar.

---

## Date business

Sursa principală când user-ul e autentificat: **Supabase**.

- CRUD clienți via `CustomersRepository`
- Servicii urmărite via `TrackedServicesRepository`
- Inspecții via `ServiceInspectionsRepository`
- `company_id` vine din profilul curent (nu din UI)
- Ștergerea unui client / tracked service cascadează inspecțiile
- Cont nou = **0** clienți / **0** servicii (fără seed cloud de demo)
- Tabela `service_revisions` rămâne pentru compatibilitate; UI-ul folosește noul model

### Migrare one-time din SharedPreferences

La primul login pe o firmă fără date cloud, dacă există date locale:

1. Importă clienții, apoi tracked services + inspections (remap id-uri)
2. Dacă există doar chei legacy `revizio_revisions`, le convertește local înainte de import
3. Marchează `revizio_cloud_migrated_v1_<companyId>`
4. La eșec parțial **nu** marchează succesul

---

## Tipuri de servicii

- CRUD în **Setări → Tipuri de servicii**
- Formularul de serviciu urmărit folosește tipurile **active**
- Ștergerea e blocată dacă tipul e folosit în `tracked_services` sau legacy `service_revisions`
- Cont nou: **5 tipuri default** per firmă

---

## Ce nu e inclus încă

Notificări email/push, Storage/documente, invitații utilizatori, plăți.
