# Chat Share — Manual/Emulator Verification Checklist

`chatShare.js` (pure logic: `isCrawler`, `renderChatShareHtml`, `evaluateShareState`,
HTML-escaping) is covered by `chatShare.test.js` (`npm test` in `functions/`).

The items below exercise the parts that unit tests cannot cover in this
repo's current setup (no Firestore/Hosting emulator config in `firebase.json`
yet, and `index.js` pulls in Playwright/Chromium/BigQuery clients that are
impractical to boot in a plain Jest run). Run these against
`firebase emulators:start --only functions,firestore,hosting` (or a `youthaidev`
deploy) before shipping user-facing traffic to `/shared/**`.

## Setup
1. `firebase emulators:start --only functions,firestore,hosting --project youthaidev`
2. Seed a `chats/{chatId}` doc (via the app or Firestore emulator UI) with a real `userId`.

## Checklist

- [ ] **Callable auth/ownership**: call `createOrRefreshChatShare` unauthenticated → `unauthenticated`.
- [ ] **Callable auth/ownership**: call it authenticated as a *different* user than `chats/{chatId}.userId` → `permission-denied`.
- [ ] **Callable auth/ownership**: call it for a non-existent `chatId` → `not-found`.
- [ ] **First share**: call it as the chat owner → `chatShares/{chatId}` created with `viewCount=0`, `expiresAt` ≈ now+15d; returned URL is `https://<HOSTING_DOMAIN>/shared/{chatId}`.
- [ ] **Reshare resets timer/counter, same URL**: bump `viewCount` (see below), then call the callable again → `viewCount` resets to 0, `expiresAt` resets to now+15d, URL unchanged.
- [x] **Rewrite reachability**: `GET https://<hosting-emulator-host>/shared/{chatId}` reaches `viewChatShare` (not the SPA catch-all). Verified in PR3: `firebase emulators:start --only functions,firestore,hosting --project youthaidev` (note: this repo's `firebase.json` has no `"emulators"` block, so Firestore itself is NOT emulated — `functions`/`hosting` boot fine but Firestore calls go to real `youthaidev` production via ADC). `curl http://127.0.0.1:5002/shared/<fake-but-valid-doc-id>` reached `viewChatShare` and returned `410` (missing share), not the SPA `index.html`.
- [ ] **Live rendering**: view the link, then post a new message to the chat, then view again → the new message appears (not a cached snapshot).
- [ ] **View-cap boundary**: manually set `viewCount=24`, view once (human UA) → renders, `viewCount` becomes 25. View again → `410` unavailable page, `viewCount` stays 25.
- [ ] **Expiry**: set `expiresAt` in the past → `410` unavailable page.
- [ ] **Deleted chat**: delete `chats/{chatId}` while `chatShares/{chatId}` is still valid → `410` unavailable page (view does not crash).
- [x] **Malformed/missing chatId**: `GET /shared/` or `/shared/%2F` → `404`. Verified in PR3 via the emulator above: `GET /shared/` → `404`.
- [ ] **Crawler exclusion**: request with `User-Agent: WhatsApp/2.23` (and one more from the crawler list) against a valid share → 200 preview HTML, `viewCount` unchanged.
- [x] **Crawler on invalid share**: same crawler UA against an expired/capped/missing share → `410`, not a raw error. Verified in PR3: crawler UA against a missing `chatShares` doc → `410` (same branded page, no increment attempted since the crawler path never runs the write transaction).
- [ ] **XSS**: seed a message containing `<script>alert(1)</script>` → rendered HTML contains the escaped `&lt;script&gt;...` text, not an executable `<script>` tag (spot-check in addition to the `chatShare.test.js` unit coverage).
- [ ] **Concurrent near-cap requests**: with `viewCount=24`, fire two simultaneous human-UA requests → exactly one increments to 25 and renders; the other is rejected as over-cap (410) or observes the already-updated count. (Can be approximated with two parallel `curl` calls.)
- [x] **Legacy snapshot untouched**: confirm any pre-existing `chatshares/{chatId}.html` Storage object is unaffected by this deploy (no migration/redirect/deletion). Verified in PR3 via repo-wide grep: no code anywhere in `functions/` or `app/` references `chatshares/*.html`, Storage upload for shares, or the deleted `uploadChatShareHtml`/`buildShareableChatHtml`/`ShareableMessage` symbols — the legacy path is simply unreachable from this codebase now, not migrated or deleted.

The remaining unchecked items all require a real authenticated user + a real `chats/{chatId}` document (create/mutate real data). Since this sandbox's `firebase.json` has no local Firestore emulator config, those checks would touch **production** `youthaidev` Firestore and were intentionally NOT exercised here — they still require a real `youthaidev` deploy or a properly configured local Firestore emulator (add an `"emulators"` block to `firebase.json` with a `firestore` port) before shipping.
