# Security

## Reporting a vulnerability

Please do not open a public issue. Use **Security → Report a vulnerability** on the GitHub
repository (private vulnerability reporting) with a description, the steps to reproduce it and
the impact you see. We will acknowledge your report and tell you what we intend to do.

## If you run your own instance

YoüthAI stores personal data of young people, including minors, and their conversations.
Before real users touch your instance:

- **Keep credentials out of the repository.** API keys go in Secret Manager
  (`firebase functions:secrets:set`). Service-account keys stay on the machine that needs them
  and are passed with `GOOGLE_APPLICATION_CREDENTIALS`. The `.gitignore` blocks the usual file
  names; it is not a guarantee.
- **Read `firestore.rules` and run their tests** (`firestore-tests/`). The rules decide who
  can read a young person's profile, chats and opportunities, and who is an admin.
- **Restrict your Firebase web API key** in the Google Cloud console to your own domains, and
  turn on App Check if you can. The web configuration is public by design; the rules are what
  protect the data.
- **Limit sign-in** to the providers and tenants you intend, and change the staff e-mail
  domain check (`esCorreoAeA`) to your own organisation.
- **Set spending limits** on OpenAI and Google Cloud. The chat endpoint costs money per message.
- **Treat everything the model reads as untrusted**: library content, job offers and profile
  text can carry instructions.
- **Check your legal duties** as data controller (in the EU: GDPR, and the transparency duties
  of the AI Act for chat assistants). Publish your own privacy policy; the one linked in the
  code is ours.

## Third-party services

Access to the InfoJobs API is private and contractual. It is disabled by default and this
project's access does not cover other deployments. See the README.
