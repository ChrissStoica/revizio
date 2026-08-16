# Deploy Revizio pe Cloudflare Pages (plan gratuit)

## Producție actuală

| | |
|---|---|
| URL | **https://revizio-72h.pages.dev** |
| Proiect Pages | `revizio` (hostname `revizio-72h`) |
| Account ID | setat în GitHub secret `CLOUDFLARE_ACCOUNT_ID` |
| Backend | Supabase proiect `cmwbntyunuofokuwfevl` |

Flux:

```text
GitHub / local build
   → flutter build web --release --pwa-strategy=none (+ dart-define Supabase)
   → wrangler pages deploy build/web
   → https://revizio-72h.pages.dev
   → Supabase Auth + Postgres
```

Cloudflare Pages **nu** rulează Flutter SDK nativ. Build-ul se face local sau în **GitHub Actions**.

---

## Fișiere din proiect

| Fișier | Rol |
|---|---|
| `web/_redirects` | SPA: `/* → /index.html` (200) — refresh pe `/login`, `/customers`, etc. |
| `web/_headers` | `Cache-Control: no-cache` pe shell (`index.html`, bootstrap, `main.dart.js`) |
| `.github/workflows/deploy-cloudflare-pages.yml` | analyze + test + build + deploy Wrangler |

**Nu** include `service_role` în client sau în secrets-urile app-ului.

---

## 1. Build local

Demo (fără cloud):

```bash
flutter build web --release --pwa-strategy=none
```

Production (cu Supabase):

```bash
flutter build web --release \
  --pwa-strategy=none \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

`--pwa-strategy=none` evită service worker-ul Flutter (cache vechi după deploy).

Output: `build/web` (include `_redirects` + `_headers` din `web/`).

Previzualizare:

```bash
cd build/web && python3 -m http.server 8080
```

---

## 2. Deploy

### A. Manual (Wrangler) — folosit deja pentru live

```bash
export CLOUDFLARE_API_TOKEN=...
export CLOUDFLARE_ACCOUNT_ID=...
npx wrangler pages deploy build/web \
  --project-name=revizio \
  --branch=main \
  --commit-dirty=true
```

Prima oară, dacă proiectul nu există:

```bash
npx wrangler pages project create revizio --production-branch=main
```

### B. GitHub Actions

1. Secrets în repo:

| Secret | Valoare |
|---|---|
| `SUPABASE_URL` | `https://xxxx.supabase.co` |
| `SUPABASE_ANON_KEY` | anon / publishable |
| `CLOUDFLARE_API_TOKEN` | token Pages Edit |
| `CLOUDFLARE_ACCOUNT_ID` | Account ID |

2. Trigger: push pe `main` sau **Actions → Deploy Cloudflare Pages → Run workflow**.

> UI-ul Cloudflare „Create app / Connect GitHub” pentru Workers **nu** e necesar. Proiectul Pages poate fi creat din Wrangler.

### C. API Token Cloudflare

[API Tokens](https://dash.cloudflare.com/profile/api-tokens) → **Edit Cloudflare Workers** (sau Pages Edit + Account Read).

Account ID: Manage account / Compute overview, sau din API cu tokenul.

---

## 3. Supabase după deploy

**Authentication → URL Configuration** (valori actuale live):

- **Site URL:** `https://revizio-72h.pages.dev`
- **Redirect URLs:**
  - `https://revizio-72h.pages.dev/**`
  - `https://*.revizio-72h.pages.dev/**`

**Providers → Email:**

- Enable email provider: ON  
- Allow new users to sign up: ON  
- Confirm email: OFF la test (SMTP free ~2–4 mailuri/oră)

Migrations SQL: vezi [SUPABASE.md](SUPABASE.md) — trebuie aplicate pe proiectul gol înainte ca register să creeze firmă/profil.

---

## 4. Cost

| Serviciu | Cost obligatoriu |
|---|---|
| Cloudflare Pages Free | Nu (în limite) |
| GitHub Actions | Nu (în limite) |
| Supabase | Conform planului existent |

---

## 5. Checklist

- [ ] https://revizio-72h.pages.dev se încarcă
- [ ] Refresh pe `/login`, `/customers`, `/revisions`, `/settings` → fără 404
- [ ] Register / Login duce pe Dashboard **fără** refresh manual
- [ ] Logout funcționează
- [ ] Date clienți / servicii / inspecții (RLS)
- [ ] După deploy nou: hard refresh o dată dacă browserul a ținut cache vechi

---

## 6. Troubleshooting

| Simptom | Cauză tipică | Remediu |
|---|---|---|
| Register → rămâne pe login | Auth tick / GoRouter | Build recent cu `completeAuthNavigation`; hard refresh |
| `Email signups are disabled` | Provider Email OFF | Auth → Providers → Email → Enable + Allow signups |
| `table companies does not exist` | Migrations neaplicate | Rulează cele 4 SQL în ordine |
| Link email → `localhost:3000` | Site URL greșit | URL Configuration → pages.dev |
| Nu primesc email | Limită SMTP free | Confirm email OFF sau SMTP custom |
| JS vechi după deploy | Cache / SW | `_headers` + `--pwa-strategy=none` + Cmd+Shift+R |
