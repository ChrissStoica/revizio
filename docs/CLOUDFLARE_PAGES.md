# Deploy Revizio pe Cloudflare Pages (plan gratuit)

Flux recomandat (stabil):

```text
GitHub → GitHub Actions (flutter build web) → Cloudflare Pages → Supabase
```

Cloudflare Pages **nu** rulează Flutter SDK în build-ul standard. De aceea build-ul se face în GitHub Actions, iar pe Pages se urcă doar `build/web`.

---

## Ce este deja în proiect

| Fișier | Rol |
|---|---|
| `web/_redirects` | SPA fallback: refresh pe `/login`, `/customers`, etc. → `index.html` (200) |
| `.github/workflows/deploy-cloudflare-pages.yml` | analyze + test + build + deploy |

Configurația Supabase rămâne prin `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`). **Nu** se folosește `service_role` în client.

---

## 1. Build local (verificare)

Fără cloud (mod local / demo):

```bash
flutter build web --release
```

Cu Supabase (production):

```bash
flutter build web --release \
  --pwa-strategy=none \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

Output: `build/web` (include `_redirects` copiat din `web/`).

Previzualizare locală:

```bash
cd build/web && python3 -m http.server 8080
```

---

## 2. Cloudflare Pages — pași manuali

### A. Creează proiectul Pages

1. Intră pe [Cloudflare Dashboard](https://dash.cloudflare.com/) → **Workers & Pages** → **Create** → **Pages**.
2. Alege **Direct Upload** (sau creează proiectul gol; deploy-ul vine din Actions).
3. Nume proiect recomandat: `revizio`.

> Nu conecta „Build with Flutter” pe Pages. Build-ul e pe GitHub Actions.

### B. API token + Account ID

1. **Account ID**: Dashboard → Workers & Pages → Overview (sidebar / URL).
2. **API Token**: [My Profile → API Tokens](https://dash.cloudflare.com/profile/api-tokens) → Create Token  
   - Template **Edit Cloudflare Workers** (include Pages) **sau** custom:  
     - Account → Cloudflare Pages → Edit  
     - Account → Account Settings → Read  

### C. Secrets / variabile în GitHub

Repo GitHub → **Settings → Secrets and variables → Actions**:

**Secrets**

| Name | Valoare |
|---|---|
| `SUPABASE_URL` | `https://xxxx.supabase.co` |
| `SUPABASE_ANON_KEY` | anon / publishable key (NU service_role) |
| `CLOUDFLARE_API_TOKEN` | tokenul de mai sus |
| `CLOUDFLARE_ACCOUNT_ID` | Account ID |

**Variables** (optional)

Nu sunt obligatorii. Numele proiectului Pages din workflow este `revizio` (poți schimba în `.github/workflows/deploy-cloudflare-pages.yml`).

### D. Branch de deploy

Workflow-ul rulează pe push la `main` și pe **Run workflow** (manual).

Dacă munca e pe alt branch, fă merge pe `main` sau rulează manual `workflow_dispatch` după ce workflow-ul e pe branch-ul curent.

---

## 3. Supabase — după ce ai URL-ul Pages

**Nu inventa URL-ul.** După primul deploy, Cloudflare afișează ceva de forma:

```text
https://revizio.pages.dev
```

sau un preview:

```text
https://<hash>.revizio.pages.dev
```

În Supabase Dashboard → **Authentication → URL Configuration**:

1. **Site URL** = URL-ul production Pages, ex. `https://revizio.pages.dev`
2. **Redirect URLs** — adaugă cel puțin:
   - `https://revizio.pages.dev/**`
   - `https://*.revizio.pages.dev/**` (preview deployments)
   - opțional local: `http://localhost:*/**`

Asta e necesar pentru reset password / linkuri din email. Login/register cu email+parolă funcționează și fără redirect custom, dar Site URL trebuie să fie corect pentru linkurile generate de Supabase.

**Nu schimba RLS** și **nu folosi service_role** în Pages / GitHub secrets pentru app.

---

## 4. Cost

| Serviciu | Plan folosit | Cost obligatoriu |
|---|---|---|
| Cloudflare Pages | Free | Nu (în limitele free) |
| GitHub Actions | Free pentru repo public / minute incluse private | Nu, în limite |
| Supabase | proiectul tău existent | Conform planului Supabase actual |

Nu e necesar domeniu custom sau plan plătit Cloudflare pentru a publica pe `*.pages.dev`.

---

## 5. Checklist după deploy

- [ ] `https://<project>.pages.dev` se încarcă
- [ ] Refresh pe `/login`, `/customers`, `/revisions`, `/settings` → fără 404
- [ ] Register / Login / Logout
- [ ] Forgot password (după Site URL / Redirect URLs)
- [ ] Date customers / revisions / services (RLS OK)
