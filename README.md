# YoüthAI

YoüthAI is a web app that helps young people find training and work, with the support of a
guidance counsellor. A young person chats with an assistant grounded in a curated library of
resources, takes a short vocational test ("Match profesional"), saves opportunities, and can
share their profile with their counsellor. Counsellors follow their participants and send them
opportunities.

It was built by [SIC4Change](https://sic4change.org) with Ayuda en Acción. The interface and
most code comments are in Spanish.

The source code is licensed under the [Apache License 2.0](LICENSE). Everything else
(documentation, texts and images) is licensed under
[Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/).
See [NOTICE](NOTICE) for attributions, the names and logos that are not covered, and
third-party terms.

[![CI](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![CodeQL](../../actions/workflows/codeql.yml/badge.svg)](../../actions/workflows/codeql.yml)

## Preview

<p align="center">
  <img src="docs/images/landing-desktop.jpg" alt="Home page on desktop" width="560">
  <img src="docs/images/landing-mobile.jpg" alt="Home page on a phone" width="186">
  <img src="docs/images/login-mobile.jpg" alt="Sign-in page on a phone" width="186">
</p>

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/chat-desktop.jpg" alt="The assistant chat, with the menu and recent conversations on the left"><br>
      <b>Chat.</b> An assistant that answers from the curated resource library. It says it is an
      AI, can be personalised from the profile, and accepts voice input.<br>
      <sub>Code: <a href="app/lib/ui/screens/chat.dart">chat.dart</a> · <a href="functions/index.js"><code>updateChat</code> in functions/index.js</a></sub>
    </td>
    <td width="50%" valign="top">
      <img src="docs/images/match-result-desktop.jpg" alt="Match profesional result: a wheel with the share of each vocational profile"><br>
      <b>Match profesional.</b> Swipe a deck of cards (yes or no, seven per profile) and get a
      wheel of five vocational profiles; tap a segment to learn about it.<br>
      <sub>Code: <a href="app/lib/ui/screens/vocacional_diagnosis.dart">vocacional_diagnosis.dart</a> · <a href="app/lib/ui/screens/vocacionalCategoriesDiagnosisResult.dart">vocacionalCategoriesDiagnosisResult.dart</a></sub>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <img src="docs/images/opportunities-desktop.jpg" alt="Mis oportunidades: saved job offers with their state and the counsellor sharing switch"><br>
      <b>Mis oportunidades.</b> Save job offers, training and your own opportunities, track their
      state (active or inactive), and choose whether your counsellor can see them.<br>
      <sub>Code: <a href="app/lib/ui/screens/my_opportunities.dart">my_opportunities.dart</a> · <a href="app/lib/ui/screens/job_search.dart">job_search.dart</a></sub>
    </td>
    <td valign="top">
      <img src="docs/images/share-results-desktop.jpg" alt="Results page to share with a counsellor by QR code"><br>
      <b>Share with a counsellor.</b> A results page with a QR code or a code, so the counsellor
      can follow the young person and send them opportunities.<br>
      <sub>Code: <a href="app/lib/ui/screens/share_results.dart">share_results.dart</a></sub>
    </td>
  </tr>
</table>

**For counsellors**: a list of participants by centre or municipality, each participant's file
(profile, results, opportunities and notes), and sending opportunities to one or several
participants ([ficha_participante.dart](app/lib/ui/screens/ficha_participante.dart),
[oportunidades_orientador.dart](app/lib/ui/screens/oportunidades_orientador.dart)).
**For admins**: users, centres and library sources in the [admin panel](youthaiAdmin/).

## How it works

```
 Flutter web app ──► Firebase Auth, Firestore (rules) ──► Cloud Functions ──► OpenAI
   (young people,         │                                 │  │          └► Pinecone (library)
    counsellors)          └── Remote Config, Storage        │  └► SMTP (send-email extension)
                                                            └► InfoJobs (optional, off)
 Next.js admin panel ──► Firebase Auth, Firestore
```

A chat message is written to Firestore; the `updateChat` trigger rewrites it into a search
query, searches the Pinecone library, asks the model for an answer with the retrieved
sources, and writes the answer back. Prompts and model settings live in the Firestore
document `config/default`, so they can be changed without a deploy.

## Documentation

| Document | For |
|---|---|
| This README | What it is, requirements, set-up |
| [docs/SETUP_CHECKLIST.md](docs/SETUP_CHECKLIST.md) | Every console and repository setting, in order |
| [SECURITY.md](SECURITY.md) | Reporting a vulnerability, hardening an instance |
| [README_evaluations.md](README_evaluations.md) | The optional answer-evaluation pipeline |

## What is in this repository

| Folder | What it is | Stack |
|---|---|---|
| `app/` | The web app for young people and counsellors | Flutter (web), Riverpod, go_router |
| `functions/` | Backend: chat, e-mail, sharing, job search proxy, scheduled jobs | Firebase Cloud Functions, Node 22 |
| `youthaiAdmin/` | Admin panel: users, centres, chat reviews, analytics | Next.js, Node 22 |
| `python_functions/` | Optional evaluation of chat answers | Firebase Functions for Python |
| `firestore.rules`, `firestore-tests/` | Database security rules and their tests | Firestore emulator |
| `extensions/` | Example configuration of the Firebase extensions in use | |
| `youthaiscript/`, `app/tool/` | One-off maintenance and data-loading scripts | Node, Python |

## Requirements

You run your own instance on your own accounts. Nothing here connects to ours.

**Accounts and services**

| Requirement | Used for | Needed |
|---|---|---|
| Firebase project on the Blaze plan (Authentication, Firestore, Storage, Hosting, Cloud Functions, Remote Config, Secret Manager) | Everything | Yes |
| OpenAI API key | Chat answers and embeddings | Yes |
| Pinecone account and index | The resource library the chat searches | Yes |
| SMTP account | Verification, sharing and notification e-mails | Yes |
| Your own library content and catalogue data | Nothing is bundled | Yes |
| Microsoft Entra app registration | Counsellor sign-up: `firestore.rules` only lets a Microsoft account of your staff domain become a counsellor | For counsellor accounts (or an admin sets `role: "Orientador"` by hand) |
| Google Analytics property | Analytics export | Optional |
| InfoJobs agreement and credentials | Job search | Optional, see below |
| Syncfusion licence (free community licence if you qualify) | Charts in the app | Yes, or replace the package |

Two Firebase projects (development and production) are recommended.

**Tools**

- Flutter with Dart SDK 3.4 or later
- Node.js 22
- Firebase CLI (`npm i -g firebase-tools`)
- Python 3 (only for the optional evaluation functions and the data-loading scripts)
- Java 25 or later (only for the Firebase emulators and the security-rules tests)

**Things you must adapt before real use**

- Staff (counsellor) sign-up only accepts e-mail addresses of one organisation's domain. The
  check is in the app, the functions and `firestore.rules`. Set yours in all of them at once
  with `scripts/set-staff-domain.sh yourorg.org`.
- Your own privacy policy, logos and texts (see "Things that still point to our deployment").
- Spending limits on OpenAI and Google Cloud: every chat message costs money.

## Set-up

### 0. Get the code

```bash
git clone https://github.com/<owner>/<repo>.git youthai
cd youthai
```

Or fork it on GitHub first if you plan to publish your changes. There is no hosted demo and
no shared backend: to see the app working you need your own Firebase project and keys.
Follow the steps below together with [the checklist](docs/SETUP_CHECKLIST.md).

### 1. Firebase project

```bash
cp .firebaserc.example .firebaserc     # then put your project id in it
firebase login
```

In the Firebase console, enable the sign-in providers you want under Authentication. The app
offers e-mail and password, Google, and Microsoft. For Microsoft sign-in, pass your tenant when
building: `--dart-define MICROSOFT_TENANT=<tenant id>` (default `organizations`).

### 2. App configuration (`app/`)

`app/lib/firebase_options.dart` ships with placeholders. Replace them with the web
configuration of your own project (Firebase console → Project settings → Your apps), or
generate the file with `flutterfire configure`. `DefaultFirebaseOptions` is production and
`DefaultFirebaseOptionsDev` is development.

```bash
cd app
flutter pub get
flutter run -d chrome --dart-define WEB_FLAVOR=dev -t lib/main_dev.dart
```

### 3. Backend configuration (`functions/`)

Non-secret settings go in an env file named after your project:

```bash
cd functions
npm install
cp .env.example .env.your-firebase-project-id   # then fill it in
```

Secrets are stored in Google Secret Manager, never in files:

```bash
firebase functions:secrets:set OPENAI_AEA_API_KEY
firebase functions:secrets:set PINECONE_AEA_API_KEY
firebase functions:secrets:set CHAT_MASTER_KEY      # long random string; obfuscates stored chats
firebase functions:secrets:set FALLBACK_API_KEY     # used by the e-mail verification callback
```

Keep `CHAT_MASTER_KEY` safe and backed up: it is the key the backend uses for stored chats.

### 4. Database rules, Remote Config and data

```bash
firebase deploy --only firestore:rules,storage,remoteconfig
```

Load the example data and make yourself admin (from `functions/`, after
`gcloud auth application-default login`):

```bash
node scripts/seed.js --project <your-project-id>
```

It creates `config/default` from [docs/config.default.example.json](docs/config.default.example.json)
(the chat does not answer without it) and a small example catalogue: the five profiles and
35 cards of the vocational test, interests, education levels, identities, one town and one
centre. It never overwrites a document that exists. Replace the examples with your own data
before real use; the prompts in `config/default` are placeholders.

Remote Config holds `min_version` and `force_update`. When `min_version` is higher than
`currentVersion` in `app/lib/constants/local_config.dart`, open tabs reload once to fetch the
new build: raise it only after the new build is deployed, never above the deployed version.

`storage.rules` lets each user upload only their own avatar (images up to 5 MB) and lets
admins read the QR codes; Cloud Functions write everything else.

The app reads several catalogue collections that you have to load yourself: `communities`,
`educationLevel`, `identifications`, `interests`, `interestsCategories`, `vocacionalCards`,
`vocacionalCategories`, `proyectos`, `centros`, `municipios`, and the training catalogue
(`formacion_*`). The results wheel of the vocational test assumes seven cards per category.
The scripts in `app/tool/` and `youthaiscript/` show how ours were loaded; they need a
service-account key of your project, passed through `GOOGLE_APPLICATION_CREDENTIALS`. No
catalogue data and no library content are included in this repository.

### 5. Extensions

The project uses the Firebase extension `firestore-send-email` for outgoing mail. Install it
from the Firebase console and use `extensions/firestore-send-email.env.example` as a guide.
The two `genai` examples record extensions installed in our projects; check whether you need them.

### 6. Deploy

```bash
cd app && flutter build web --dart-define WEB_FLAVOR=prod -t lib/main_prod.dart && cd ..
firebase deploy --only functions,hosting
```

After the first deploy, copy the URL of the `verifyEmailCallback` function into
`CALLBACK_FN_URL` in your env file and deploy the functions again.

### 7. Admin panel (`youthaiAdmin/`)

```bash
cd youthaiAdmin
npm install
cp .env.example .env.local    # your Firebase web configuration: fill it in first,
npm run dev                   # an empty API key fails with auth/invalid-api-key
                              # http://localhost:9002
```

An account is an admin when its `users/<uid>` document has `role: "Admin"`. Create the
account in Firebase console → Authentication → Add user (e-mail and password), then from
`functions/` run `node scripts/seed.js --project <id> --admin <email> --only-admin`. That also
marks its e-mail as verified, so it works before outgoing mail does. To deploy the panel, copy `youthaiAdmin/.firebaserc.example` to
`youthaiAdmin/.firebaserc` with your project and hosting site, then run
`firebase deploy --only hosting:admin` from `youthaiAdmin/`.

## The real services, step by step

The emulators prove the code; these are the accounts a real instance needs. Do them in this
order, and tick [the checklist](docs/SETUP_CHECKLIST.md) as you go.

**Firebase project**
1. https://console.firebase.google.com → Add project. Then Upgrade → **Blaze** (Functions and
   Secret Manager need it). Set a budget alert in Google Cloud → Billing → Budgets.
2. Build → **Firestore** → Create database, production mode. The location is permanent;
   `eur3` matches `DATABASE_REGION` in the mail extension example.
3. Build → **Storage** → Get started. Its bucket name (`<project>.firebasestorage.app`) goes in
   `STORAGE_BUCKET_NAME`.
4. Project settings → Your apps → **Web** (`</>`). Copy the config into
   `app/lib/firebase_options.dart` and `youthaiAdmin/.env.local`.
5. `cp .firebaserc.example .firebaserc`, put the project id in it, `firebase login`.

**E-mail and password sign-in** (the one every user needs)
1. Authentication → Sign-in method → **Email/Password** → enable.
2. Authentication → Templates → Email address verification → edit → **Customize action URL**
   → `https://<project>.web.app/auth/action` (or your own domain).
3. Authentication → Settings → **Authorized domains**: add your custom domain if you use one.

**Google sign-in** (optional)
1. Sign-in method → **Google** → enable, choose the support e-mail. Nothing else: Firebase
   creates the OAuth client. Your domain must be in Authorized domains (above).

**Microsoft sign-in** (needed for counsellors, unless an admin sets their role by hand)
1. https://entra.microsoft.com → App registrations → New registration. Supported account
   types: *Accounts in any organizational directory* (or only yours).
2. Firebase → Sign-in method → **Microsoft** → enable. Copy the **redirect URI** it shows
   (`https://<project>.firebaseapp.com/__/auth/handler`) into the Entra app → Authentication →
   Add a platform → Web.
3. Entra app → Certificates & secrets → New client secret. Paste the Application (client) ID
   and the secret **value** into the Firebase Microsoft provider. Note when the secret
   expires: sign-in stops working that day.
4. Build the app with `--dart-define MICROSOFT_TENANT=<your Directory (tenant) ID>` so only your
   organisation's accounts can sign in. Run `scripts/set-staff-domain.sh yourorg.org` so those
   accounts become counsellors.

**Outgoing e-mail (SMTP)**
1. Any SMTP provider (Google Workspace, Microsoft 365, Brevo, SendGrid, Mailgun…). Get its
   host, port (465 with SSL), user and password, and a sender address on your domain.
2. Firebase → Extensions → **Trigger Email from Firestore** (`firestore-send-email`) →
   Install. Answer with the values of `extensions/firestore-send-email.env.example`:
   SMTP connection URI `smtps://<user>@<host>:465`, the SMTP password (the installer stores it
   in Secret Manager), Email documents collection `mail`, default FROM your sender.
3. Add SPF and DKIM records for the sender's domain at your DNS provider (your SMTP provider
   gives them), or the verification e-mails land in spam.
4. Test: sign up in the app. The document in `mail` gets `delivery.state: SUCCESS`, or the
   SMTP error in `delivery.error`.

**OpenAI**
1. https://platform.openai.com → API keys → Create a key in a project of its own. Set a
   monthly limit under Limits.
2. `firebase functions:secrets:set OPENAI_AEA_API_KEY`. The functions use `gpt-4o-mini`
   (chat) and `text-embedding-3-large` (search).

**Pinecone** (the library the chat answers from)
1. https://app.pinecone.io → Create index: **dimension 3072**, **metric cosine** (that is what
   `text-embedding-3-large` produces; `min_score` in `config/default` assumes cosine),
   serverless, any region.
2. Copy the index **name** to `PINECONE_AEA_INDEX` and its **host**
   (`https://<index>-<id>.svc.<region>.pinecone.io`) to `PINECONE_AEA_HOST` in
   `functions/.env.<project>`. API keys → create one →
   `firebase functions:secrets:set PINECONE_AEA_API_KEY`.
3. The chat also reranks with Pinecone's hosted `bge-reranker-v2-m3`
   (`rerankingModel` in `config/default`); check that your Pinecone plan includes it.
4. Load content from the admin panel → **Información Secundaria** → add a resource with its
   URL. The functions (`onWebChange`, then `createUrlFilesFromClient`, `createFile` and
   `vectorizeFileForPinecone`) download the page or document, split it and store it in the
   index. The resource shows «Actualizando...» while this runs and «Actualizada» when it is done; until the index has
   content the chat answers with `noDataPrompt`.
5. Keep `embeddingModel` in `config/default` as `text-embedding-3-large`. The storing
   functions use that model, hard-coded in `functions/index.js`. With a different model the
   searches fail on the dimension.

**The other two secrets**
- `CHAT_MASTER_KEY`: `openssl rand -hex 32`, then `firebase functions:secrets:set
  CHAT_MASTER_KEY`. Keep a copy somewhere safe: stored chats depend on it.
- `FALLBACK_API_KEY`: the same, a random string. The e-mail verification callback uses it.

**Python evaluation functions** (optional; they score answers written to `evaluations`)
1. Put `OPENAI_API_KEY=<key>` in `python_functions/functions/.env.<project>` (gitignored).
2. Follow "Optional: answer evaluation" below to deploy them.

## First sign-in, and what blocks it

1. Sign up in the app as a young person with e-mail and password. Sign-up sends a
   verification e-mail through the `firestore-send-email` extension (step 5); the account
   stays at "verify your e-mail" until the link is opened.
2. No mail arriving? Check the `mail` collection in Firestore: each document gets a
   `delivery` field with the SMTP error. Until mail works, `node scripts/seed.js --project
   <id> --admin <email> --only-admin` verifies an account by hand (and makes it admin).
3. The link opens `verifyEmailCallback`, which needs `CALLBACK_FN_URL`, `CONTINUE_URL` and
   `HOSTING_DOMAIN` right in `functions/.env.<project>` and the action URL of step 2 of the
   checklist.
4. Google sign-in needs your domain under Authentication → Settings → Authorized domains.
   Counsellors sign up only with a Microsoft account of the staff domain (see above). Without
   Microsoft, sign up as anyone and have an admin set `role: "Orientador"` on the
   `users/<uid>` document in the console.

## Run locally with the emulators

Everything (sign-up, e-mail verification, the profile, the vocational test, the chat and the
admin panel) runs on your machine with the demo project `demo-youthai`: no Firebase project,
no billing and no real keys. Needs Java 25 (`java -version`).

```bash
# 1. functions: demo config is already in functions/.env.demo-youthai; add test secrets
cd functions && npm ci
printf 'OPENAI_AEA_API_KEY=demo\nPINECONE_AEA_API_KEY=demo\nCHAT_MASTER_KEY=%s\nFALLBACK_API_KEY=demo\n' \
  "$(openssl rand -hex 32)" > .secret.local
cd ..

# 2. the app, built for the emulators
cd app && flutter pub get
flutter build web --profile -t lib/main_dev.dart \
  --dart-define WEB_FLAVOR=dev --dart-define USE_EMULATORS=true
cd ..

# 3. the emulators (keep this terminal open)
firebase emulators:start --project demo-youthai --only auth,firestore,functions,storage,hosting

# 4. in another terminal: the example data
cd functions && FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 \
  node scripts/seed.js --project demo-youthai
```

- The app is on http://localhost:5002 and shows a red "Running in emulator mode" banner.
  The emulator UI is on http://localhost:4000. Ports are in `firebase.json` (hosting uses
  5002 because macOS keeps 5000 for AirPlay).
- **Verification e-mails are not sent.** After you sign up, open the emulator UI →
  Firestore → `mail`, copy the link from the newest document's `message.html` and open it in
  the same browser. It verifies the account and takes you back to the app.
- **First admin:** sign up (or add a user in the emulator UI → Authentication), then
  `node scripts/seed.js --project demo-youthai --admin <email> --only-admin` with the same
  two variables as step 4.
- **Admin panel:** put `NEXT_PUBLIC_USE_EMULATORS=true` in `youthaiAdmin/.env.local`, then
  `npm ci && npm run dev` there and sign in at http://localhost:9002 with that admin.
- The chat saves messages, but answers fail: the OpenAI key is a placeholder. Put a real key
  in `.secret.local` to try answers. Analytics and Remote Config log API-key errors; that is
  expected in demo mode.
- Emulator data is lost when you stop them. Add `--import ./.emu --export-on-exit` to keep it.
- A release or `--profile` build starts signed out after every reload, so a saved session
  never reaches Google's servers. `flutter run` (debug) keeps the session.

## Optional: answer evaluation (`python_functions/`)

Python functions that score chat answers. They need `OPENAI_API_KEY` in their environment.

```bash
cd python_functions/functions
python -m venv venv && source venv/bin/activate
pip install -r requirements.txt
```

To deploy them, point `functions.source` in `firebase.json` at `python_functions/functions`,
run `firebase deploy --only functions:FUNCTION_NAME`, and set it back to `functions`.
See `README_evaluations.md`. Notes on adding sources to the library scraper are in
`docs/scraping_clients.txt`.

## Job search (InfoJobs)

The job search uses the InfoJobs API. **Access to that API is private and governed by a
contract between InfoJobs and each organisation. This project's access does not extend to
you, and no InfoJobs credentials are included.**

The feature is therefore **off by default**: the scheduled jobs that mirror offers are not
deployed, and the search screen answers that it is not configured. The rest of the app works
without it.

To turn it on you need your own agreement with InfoJobs and your own credentials:

```bash
firebase functions:secrets:set INFOJOBS_CLIENT_ID
firebase functions:secrets:set INFOJOBS_API_KEY
# and in functions/.env.<project>:  INFOJOBS_ENABLED=true
```

You are responsible for complying with InfoJobs' terms, including how offers are stored and
displayed. `app/lib/constants/infojobs_filters.dart` contains filter values taken from the
InfoJobs dictionaries.

## Tests

```bash
cd functions && npm test                 # backend logic
cd firestore-tests && npm install && npm test   # Firestore and Storage rules, needs Java 25
cd app && flutter test                   # app
```

## Things that still point to our deployment

These are not secrets, but you will want to replace them:

- Logo, video and privacy-policy URLs in `app/lib/constants/strings.dart` and in the e-mail
  templates in `functions/index.js` and `functions/shareOpportunity.js`.
- The cookie banner in `app/web/index.html` (Cookiebot with our account id).
- The prompts, texts and catalogue structure, which were written for Spain.

## Tools and services that help

Established, free-to-start tools that fit this stack. The first group is already wired in.

| Tool | What it does here | Status |
|---|---|---|
| [GitHub Actions](.github/workflows/ci.yml) | Tests, rules tests, app and admin builds on every pull request | Included |
| [gitleaks](https://github.com/gitleaks/gitleaks) | Blocks committed keys (CI job and `.gitleaks.toml`) | Included |
| [CodeQL](https://codeql.github.com) | Static security analysis of JS/TS, Python and workflows | Included |
| [Firebase Local Emulator Suite](https://firebase.google.com/docs/emulator-suite) | Runs Firestore, Auth and Functions locally; the rules tests use it | Used by tests |
| [`@firebase/rules-unit-testing`](https://www.npmjs.com/package/@firebase/rules-unit-testing) | Unit tests for `firestore.rules` | Used by tests |
| [FlutterFire CLI](https://firebase.google.com/docs/flutter/setup) | Generates `firebase_options.dart` for your project | Recommended |
| [OSV-Scanner](https://github.com/google/osv-scanner) | One scan of all lockfiles, including `pubspec.lock` and Python | Recommended |
| [pip-audit](https://github.com/pypa/pip-audit) | Vulnerabilities in `python_functions` requirements | Recommended |
| [OpenSSF Scorecard](https://github.com/ossf/scorecard-action) | Scores the repository's security practices | Recommended |
| [Firebase App Check](https://firebase.google.com/docs/app-check) | Rejects requests that do not come from your app | Recommended |

## Security

See [SECURITY.md](SECURITY.md) for how to report a vulnerability and what to check before you
put an instance in front of real users. The app handles personal data of young people, some of
them minors: you are the data controller of your own instance.
