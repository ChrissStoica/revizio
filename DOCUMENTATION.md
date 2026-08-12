# Revizio — Documentație aplicație

Aplicație Flutter pentru urmărirea **reviziilor periodice** ale clienților (împământare, instalații electrice, centrale, pompe, extinctoare etc.).

Versiunea curentă este un **MVP local**: date pe dispozitiv, fără backend, autentificare sau notificări reale.

---

## Cuprins

1. [Ce face aplicația](#1-ce-face-aplicația)
2. [Stack tehnic](#2-stack-tehnic)
3. [Arhitectură](#3-arhitectură)
4. [Modele de date](#4-modele-de-date)
5. [Persistență](#5-persistență)
6. [Ecrane și funcționalități](#6-ecrane-și-funcționalități)
7. [Statusuri revizii](#7-statusuri-revizii)
8. [Navigare și layout responsive](#8-navigare-și-layout-responsive)
9. [Ce nu este implementat încă](#9-ce-nu-este-implementat-încă)
10. [Cum rulezi proiectul](#10-cum-rulezi-proiectul)

---

## 1. Ce face aplicația

Revizio ajută o firmă de service să:

- țină evidența **clienților** (firme + contacte);
- înregistreze **revizii / verificări periodice** pe fiecare client;
- vadă ce expiră **azi, în 7 zile, în 30 zile** sau este deja **expirat**;
- marcheze o revizie ca **contactată**;
- **adauge, editeze și șteargă** clienți și revizii;
- vizualizeze scadențele într-un **calendar lunar**;
- păstreze datele **local**, între reporniri.

---

## 2. Stack tehnic

| Componentă | Tehnologie |
|---|---|
| UI | Flutter, Material 3 |
| State management | Riverpod |
| Routing | go_router |
| Persistență | shared_preferences (JSON) |
| Formatare date | intl (`dd.MM.yyyy`) |
| Platforme țintă | Web, iOS, Android (și desktop via Flutter) |

---

## 3. Arhitectură

```
lib/
  main.dart                 # bootstrap + LocalStore
  models/                   # Customer, ServiceRevision
  data/
    local_store.dart        # citire/scriere SharedPreferences
    mock_data.dart          # seed demo + categorii servicii
  providers/
    app_providers.dart      # AppState + mutații + persist
  navigation/
    app_router.dart         # rute
    app_shell.dart          # sidebar / rail / bottom nav
  features/
    dashboard/
    customers/
    revisions/
    calendar/
    settings/
  core/
    theme/
    utils/                  # status, date, breakpoints
    widgets/                # componente UI comune
```

**Flux de date:**

1. La pornire, `main` creează `LocalStore` și apelează `loadOrSeed()`.
2. `AppStateNotifier` încarcă clienții și reviziile din store.
3. UI-ul citește starea prin Riverpod (`customersProvider`, `revisionsProvider` etc.).
4. Orice creare / editare / ștergere / „marchează contactat” actualizează starea și o salvează în store.

---

## 4. Modele de date

### Client (`Customer`)

| Câmp | Descriere |
|---|---|
| `id` | Identificator unic |
| `companyName` | Nume firmă |
| `contactName` | Persoană de contact |
| `phone` | Telefon |
| `email` | Email |
| `address` | Adresă |
| `city` | Oraș |

### Revizie (`ServiceRevision`)

| Câmp | Descriere |
|---|---|
| `id` | Identificator unic |
| `customerId` | Client asociat |
| `title` | Denumire / identificator |
| `category` | Tip serviciu |
| `location` | Locație (implicit orașul clientului) |
| `lastInspectionDate` | Data ultimei verificări |
| `nextInspectionDate` | Data următoarei verificări (folosită în calendar și status) |
| `recurrenceMonths` | Periodicitate în luni (3 / 6 / 12 / 24 / personalizat) |
| `notes` | Observații |
| `contacted` | Dacă clientul a fost contactat pentru această scadență |

### Categorii de serviciu (demo)

- Verificare instalație de împământare  
- Verificare instalație electrică  
- Verificare centrală termică  
- Verificare pompe  
- Verificare extinctoare  

---

## 5. Persistență

- Stocare: **SharedPreferences**, chei `revizio_customers` și `revizio_revisions` (JSON).
- **Primul launch:** dacă nu există date salvate, se face seed o singură dată din `MockData` (8 clienți, 18 revizii).
- Ulterior, datele din store sunt **sursa de adevăr** (nu mock-ul).
- Se salvează automat la:
  - adăugare / editare / ștergere client;
  - adăugare / editare / ștergere revizie;
  - marcarea unei revizii ca contactată.
- La ștergerea unui client se șterg și **toate reviziile** asociate.

---

## 6. Ecrane și funcționalități

### Dashboard (`/`)

- KPI-uri: expirate, în 7 zile, în 30 zile, număr clienți.
- Listă **„Necesită atenție”** (revizii cu scadență în ≤ 30 zile sau expirate).
- Acțiuni pe element:
  - vezi client;
  - marchează contactat;
  - „Programează” — momentan doar mesaj demo (fără logică reală).
- Link „Vezi toate” către lista de revizii.

### Clienți (`/customers`)

- Listă clienți (tabel pe ecran lat, carduri pe ecran îngust).
- Căutare după firmă, contact, oraș, email, telefon.
- Afișează nr. de servicii, următoarea expirare și statusul acesteia.
- **Adaugă client** (formular validat).

### Detaliu client (`/customers/:id`)

- Date de contact.
- **Editează** / **Șterge** client (ștergerea cere confirmare).
- Listă revizii ale clientului, sortate după scadență.
- **Adaugă / editează / șterge** revizie (ștergerea cere confirmare).
- Dialog **Detalii** pentru o revizie.

### Revizii (`/revisions`)

- Toate reviziile din aplicație.
- Filtre: toate / expirate / 7 / 30 / 90 zile.
- Filtru tip serviciu + căutare text.
- Tap pe un element → navigare la client.

### Calendar (`/calendar`)

- Vizualizare **lunară** pe baza `nextInspectionDate`.
- Navigare lună anterioară / următoare + buton **Azi**.
- Zilele cu revizii sunt marcate.
- La selectarea unei zile: listă cu reviziile din ziua respectivă.
- Din listă: **Detalii** revizie și deschidere **Client**.
- Se actualizează automat când se adaugă / editează / șterge o revizie.

### Setări (`/settings`)

- Ecran placeholder: profil firmă + switch-uri pentru notificări (**dezactivate**).
- Nu salvează setări reale.

---

## 7. Statusuri revizii

Calculat față de data de azi și `nextInspectionDate`:

| Zile până la scadență | Status | Etichetă UI |
|---|---|---|
| &lt; 0 | `expired` | Expirat |
| 0–7 | `urgent` | Urgent |
| 8–30 | `soon` | În curând |
| 31–90 | `upcoming` | Programare recomandată |
| &gt; 90 | `active` | Activ |

Statusul din lista de clienți = statusul **celei mai apropiate** scadențe a acelui client.

---

## 8. Navigare și layout responsive

Rute: `/`, `/customers`, `/customers/:id`, `/revisions`, `/calendar`, `/settings`.

| Lățime | Shell |
|---|---|
| &lt; 768 px (mobile) | AppBar + NavigationBar jos |
| 768–1099 (tablet) | NavigationRail + top bar |
| ≥ 1100 (desktop) | Sidebar + top bar |

Listele late (≥ ~900 px) folosesc tabele; pe ecrane înguste apar carduri.

Utilizatorul din shell este demo: **Admin Demo / Firma ta SRL**. Butoanele de căutare și notificări din top bar sunt stub (fără acțiune).

---

## 9. Ce nu este implementat încă

- Backend / sync cloud / multi-user  
- Autentificare reală  
- Notificări email / push  
- Programare reală a unei revizii (butonul din Dashboard e demo)  
- Editare tipuri de servicii sau profil firmă din Setări  
- Dark mode, export, roluri, sync offline avansat  

---

## 10. Cum rulezi proiectul

```bash
flutter pub get
flutter run
```

Exemple de device:

```bash
flutter devices
flutter run -d chrome
flutter run -d macos   # sau windows / linux / emulator
```

Verificări utile:

```bash
flutter analyze
flutter test
```

---

## Rezumat pe scurt

Revizio este un MVP de gestiune a reviziilor periodice: clienți + revizii cu CRUD complet, dashboard de atenție, filtre, calendar pe scadențe și persistență locală. Următoarele etape naturale: autentificare, backend, notificări reale și setări funcționale.
