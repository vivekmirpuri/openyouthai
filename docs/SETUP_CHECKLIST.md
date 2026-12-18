# Settings checklist

Everything that has to be configured for an instance to work and be safe. Tick it in order.
Values in `<angle brackets>` are yours.

## 1. Google Cloud and Firebase project

- [ ] Project created and on the **Blaze** plan.
- [ ] **Budget alert** set in Google Cloud Billing (and a usage limit in OpenAI).
- [ ] **Firestore** created (Native mode). Choose the location once: it cannot be changed.
- [ ] **Storage** enabled, and `storage.rules` deployed (`firebase deploy --only storage`).
      Without them a new bucket refuses the avatar upload. `STORAGE_BUCKET_NAME` in the
      functions env file must be this bucket, or the QR code of each new user fails.
- [ ] **Secret Manager** API enabled (the first `firebase functions:secrets:set` offers it).
- [ ] Web app registered (Project settings → Your apps → Web). Its config goes in
      `app/lib/firebase_options.dart` and `youthaiAdmin/.env.local`.
- [ ] **API key restricted** (Google Cloud → APIs & Services → Credentials): HTTP referrers
      limited to your domains and `localhost`.
- [ ] **App Check** (reCAPTCHA Enterprise) considered for the web app and enforced on
      Firestore and Functions once it works.

## 2. Authentication

- [ ] Providers enabled: e-mail/password, Google, and Microsoft if staff use it.
- [ ] **Authorized domains** include your hosting domain(s).
- [ ] E-mail templates → **Customize action URL** set to `https://<your-domain>/auth/action`,
      so verification and password-reset links open inside the app.
- [ ] Microsoft: an Entra app registration whose redirect URI is the one Firebase shows, and
      the app built with `--dart-define MICROSOFT_TENANT=<tenant id>`.
- [ ] Staff e-mail domain changed from `@ayudaenaccion.org` to yours:
      `scripts/set-staff-domain.sh yourorg.org` (app, `functions/aea.js`, `firestore.rules`
      and their tests). Then the support address `correoOtraOrganizacion` in
      `app/lib/ui/screens/registro.dart`.
- [ ] At least one admin: create the account (Authentication → Add user, or sign up), then
      `node scripts/seed.js --project <id> --admin <email> --only-admin` from `functions/`.
      It sets `role: "Admin"` (read by `isAdmin()` in `firestore.rules`) and verifies the
      e-mail. Users cannot set it themselves.

## 3. Cloud Functions

- [ ] `functions/.env.<project-id>` created from `functions/.env.example`:
      `PINECONE_AEA_INDEX`, `PINECONE_AEA_HOST`, `HOSTING_DOMAIN`, `CONTINUE_URL`,
      `CALLBACK_FN_URL` (after the first deploy), `STORAGE_BUCKET_NAME`, `APP_ADMIN_EMAIL`,
      `APP_URL`, optional `GA_PROPERTY_ID`, `FORM_WEBHOOK_SECRET` (only if you use the
      evaluation-form Apps Script), `INFOJOBS_ENABLED=false`.
- [ ] Secrets set with `firebase functions:secrets:set`: `OPENAI_AEA_API_KEY`,
      `PINECONE_AEA_API_KEY`, `CHAT_MASTER_KEY`, `FALLBACK_API_KEY`. Only with your own
      InfoJobs agreement: `INFOJOBS_CLIENT_ID`, `INFOJOBS_API_KEY`.
- [ ] Functions deploy to `us-central1` and two to `europe-west1`. The app calls
      `https://us-central1-<project>.cloudfunctions.net/...`; keep that region or change both.
- [ ] Scheduled jobs reviewed in `functions/index.js` (`onSchedule`): each one runs and
      costs money once deployed.

## 4. Data

- [ ] Example data loaded: `node scripts/seed.js --project <id>` from `functions/`. It creates
      **`config/default`** (prompts, models and search settings, read on every chat message)
      and a minimal catalogue, and never overwrites existing documents.
- [ ] Your own prompts in `config/default` and your own catalogue collections loaded: `communities`, `educationLevel`, `identifications`,
      `interests`, `interestsCategories`, `vocacionalCards` (seven per category),
      `vocacionalCategories`, `proyectos`, `centros`, `municipios`, `formacion_*`.
- [ ] Pinecone index created with **dimension 3072, metric cosine** (`text-embedding-3-large`),
      `embeddingModel` in `config/default` left as `text-embedding-3-large`, and your library
      loaded from the admin panel → Información Secundaria (README, "The real services").
- [ ] Firestore and Storage rules deployed and their tests passing (`firestore-tests/`).

## 5. Remote Config

- [ ] Parameters published: `min_version` (never above `currentVersion` in
      `app/lib/constants/local_config.dart` of the deployed build), `force_update`, `geminiModel`, `promptText`,
      `promptTextTest`. Start from `remoteconfig.template.json`.

## 6. E-mail

- [ ] Extension `firestore-send-email` installed, with your SMTP URI, sender address and the
      SMTP password in Secret Manager (`extensions/firestore-send-email.env.example`).
- [ ] SPF, DKIM and DMARC set for the sending domain, or mail lands in spam.

## 7. Branding and legal

- [ ] Logos, videos and privacy-policy URLs replaced (`app/lib/constants/strings.dart`, the
      e-mail templates in `functions/index.js` and `functions/shareOpportunity.js`).
- [ ] Cookie banner: `app/web/index.html` loads Cookiebot with **our** account id. Replace it
      with your consent tool (the cookie-settings link in `app/lib/ui/screens/landing.dart`
      calls `Cookiebot.renew`, so change it too if you remove Cookiebot).
- [ ] Your own privacy policy, terms and, in the EU, a record of processing and the AI-chat
      transparency notice.

## 8. GitHub repository (if you publish your fork)

- [ ] Settings → Code security: **Dependabot alerts and security updates**, **secret
      scanning** and **push protection**, **private vulnerability reporting** on.
- [ ] **CodeQL** runs (`.github/workflows/codeql.yml`); results under Security → Code scanning.
- [ ] Branch protection on `main`: pull request required, CI checks required
      (`.github/workflows/ci.yml`).
- [ ] Actions → General: workflow permissions set to read-only by default.
