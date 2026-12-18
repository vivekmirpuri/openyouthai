"use strict";

/**
 * Pure, framework-free helpers for the live chat share feature.
 * Kept dependency-free (Node builtins only) so they can be unit tested
 * without loading the rest of the Cloud Functions codebase (admin SDK,
 * playwright, BigQuery, etc.).
 *
 * Wired up by index.js:
 *   - createOrRefreshChatShare (callable) uses SHARE_TTL_MS/VIEW_CAP semantics
 *   - viewChatShare (public onRequest) uses isCrawler/evaluateShareState/renderChatShareHtml
 */

const VIEW_CAP = 25;
const SHARE_TTL_DAYS = 15;
const SHARE_TTL_MS = SHARE_TTL_DAYS * 24 * 60 * 60 * 1000;

// Known link-preview / unfurler crawlers. Case-insensitive substring match.
const CRAWLER_UA_PATTERN = new RegExp(
  [
    "facebookexternalhit",
    "Twitterbot",
    "Slackbot",
    "WhatsApp",
    "TelegramBot",
    "LinkedInBot",
    "Discordbot",
    "Googlebot",
    "bingbot",
    "redditbot",
    "Pinterest",
    "embedly",
    "Applebot",
  ].join("|"),
  "i"
);

function isCrawler(userAgent) {
  if (!userAgent) return false;
  return CRAWLER_UA_PATTERN.test(userAgent);
}

function escapeHtml(value) {
  return String(value === undefined || value === null ? "" : value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function formatDate(date) {
  if (!date) return "";
  const d = date instanceof Date ? date : new Date(date);
  if (Number.isNaN(d.getTime())) return "";
  const pad = (n) => String(n).padStart(2, "0");
  return `${pad(d.getDate())}/${pad(d.getMonth() + 1)}/${d.getFullYear()} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/**
 * Server-side live render of a shared chat (originally ported from the now
 * removed Dart `buildShareableChatHtml`, which built a static HTML snapshot
 * uploaded to Storage; that client-side path was deleted when sharing moved
 * to this live, server-rendered callable+endpoint pair).
 * message/title content is user/LLM text and MUST be HTML-escaped (XSS gate).
 */
function renderChatShareHtml({ title, createdAt, messages }) {
  const safeTitle = escapeHtml(title);

  const messagesHtml = (messages || [])
    .map((message) => {
      const time = formatDate(message.time);
      const escapedText = escapeHtml(message.text).replace(/\n/g, "<br>");
      const role = message.isAgent ? "agent" : "user";
      return `
      <div class="message ${role}">
        <div class="bubble">${escapedText}</div>
        <div class="time">${time}</div>
      </div>`;
    })
    .join("\n");

  return `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${safeTitle}</title>
<style>
  * { box-sizing: border-box; }
  body {
    margin: 0;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    background: #FFF8F1;
    color: #24262B;
    padding: 24px;
  }
  .header { max-width: 720px; margin: 0 auto 24px; }
  .header h1 { color: #F87C56; font-size: 20px; margin: 0 0 4px; }
  .header .date { color: #7A8089; font-size: 13px; }
  .messages { max-width: 720px; margin: 0 auto; display: flex; flex-direction: column; gap: 12px; }
  .message { display: flex; flex-direction: column; max-width: 75%; }
  .message.user { align-self: flex-end; align-items: flex-end; }
  .message.agent { align-self: flex-start; align-items: flex-start; }
  .bubble { padding: 12px 16px; border-radius: 20px; white-space: pre-wrap; word-wrap: break-word; }
  .message.user .bubble { background: #F87C56; color: #fff; border-bottom-right-radius: 4px; }
  .message.agent .bubble { background: #fff; color: #24262B; border: 1px solid #E7E8E9; border-bottom-left-radius: 4px; }
  .time { font-size: 11px; color: #7A8089; margin-top: 4px; padding: 0 4px; }
</style>
</head>
<body>
  <div class="header">
    <h1>${safeTitle}</h1>
    <div class="date">${formatDate(createdAt)}</div>
  </div>
  <div class="messages">
${messagesHtml}
  </div>
</body>
</html>
`;
}

/** Branded 410 page for expired/exhausted/deleted shares. */
function renderUnavailableHtml() {
  return `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Enlace no disponible</title>
<style>
  body {
    margin: 0;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    background: #FFF8F1;
    color: #24262B;
    display: flex;
    align-items: center;
    justify-content: center;
    min-height: 100vh;
    padding: 24px;
    text-align: center;
  }
  .card { max-width: 420px; }
  h1 { color: #F87C56; font-size: 22px; margin-bottom: 8px; }
  p { color: #7A8089; font-size: 15px; }
</style>
</head>
<body>
  <div class="card">
    <h1>Este enlace ya no está disponible</h1>
    <p>El enlace ha caducado, alcanzó el límite de visualizaciones, o el chat ya no existe.</p>
  </div>
</body>
</html>
`;
}

/**
 * Pure read-check decision for the chatShares/{chatId} cap+expiry transaction.
 * viewCount>=VIEW_CAP is checked BEFORE increment, so the 25th visit (viewCount
 * going 24->25) succeeds and the 26th (viewCount already 25) is rejected.
 */
function evaluateShareState({ exists, expiresAt, viewCount }, now = new Date()) {
  if (!exists) {
    return { ok: false, reason: "missing" };
  }
  const expiryDate = expiresAt instanceof Date ? expiresAt : new Date(expiresAt);
  if (!(now < expiryDate)) {
    return { ok: false, reason: "expired" };
  }
  if ((viewCount || 0) >= VIEW_CAP) {
    return { ok: false, reason: "capped" };
  }
  return { ok: true, reason: null };
}

module.exports = {
  VIEW_CAP,
  SHARE_TTL_DAYS,
  SHARE_TTL_MS,
  isCrawler,
  escapeHtml,
  formatDate,
  renderChatShareHtml,
  renderUnavailableHtml,
  evaluateShareState,
};
