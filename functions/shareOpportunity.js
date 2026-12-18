/**
 * Compartir una oportunidad de "Mis oportunidades" con la persona orientadora
 * (frames 08, 08c y 08d del Figma). Lógica pura, probada sin desplegar; el
 * callable de index.js solo lee Firestore y escribe el correo.
 */

// Lo mismo que pide el aviso de 08d: algo, arroba, dominio con punto.
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MAX_MESSAGE = 1000;

const TYPE_LABELS = {
  empleo: 'Empleo',
  formacion: 'Formación',
  personalizada: 'Personalizada',
};

function isValidEmail(value) {
  return EMAIL_RE.test(String(value ?? '').trim());
}

/** El correo tal cual y en minúsculas: Auth suele guardarlo en minúsculas. */
function emailCandidates(value) {
  const email = String(value ?? '').trim();
  return [...new Set([email, email.toLowerCase()])];
}

/**
 * La persona orientadora entre los usuarios con ese correo: quien tiene rol de
 * orientador/a y sigue de alta. Si la hay, el correo va a la dirección con la
 * que se dio de alta y la tarjeta enseña su nombre.
 */
function pickOrientator(users) {
  return users.find((u) => u && u.role === 'Orientador' && u.removed !== true && u.email) || null;
}

/**
 * A quién va el correo. Se puede compartir con cualquier dirección (el Figma
 * quitó el "correo no encontrado"); si es de una orientadora de YoüthAI, con su
 * correo de alta y su nombre, y si no, con lo escrito y sin nombre.
 */
function recipientFor(orientator, email) {
  if (orientator) {
    return { to: orientator.email, name: fullName(orientator) || orientator.email };
  }
  return { to: String(email ?? '').trim(), name: '' };
}

/**
 * Id del documento en users/{uid}/opportunities: el de InfoJobs, el de
 * Firestore o el de una formación (titulo@centro@modalidad). Nada de "/".
 */
function isValidOpportunityId(value) {
  return /^[A-Za-z0-9_.@-]{1,200}$/.test(String(value ?? ''));
}

/**
 * Tope diario de correos por persona: el formulario ya escribe a cualquier
 * dirección y no debe servir para mandar spam. Devuelve el contador nuevo, o
 * null si sumar `n` pasaría del tope de hoy (compartirOportunidad cuenta
 * destinatarios con su propio tope).
 */
const MAX_SHARES_PER_DAY = 20;
function nextShareCount(current, today, n = 1, max = MAX_SHARES_PER_DAY) {
  const count = current && current.day === today ? Number(current.count) || 0 : 0;
  return count + n > max ? null : { day: today, count: count + n };
}

function fullName(user) {
  return [user?.name, user?.surnames]
    .map((part) => String(part ?? '').trim())
    .filter(Boolean)
    .join(' ');
}

function cleanMessage(value) {
  return String(value ?? '').trim().slice(0, MAX_MESSAGE);
}

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (c) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  })[c]);
}

/** Solo enlaces http(s): el enlace lo escribe la persona en las personalizadas. */
function safeUrl(value) {
  const url = String(value ?? '').trim();
  return /^https?:\/\/\S+$/i.test(url) ? url : '';
}

function shareSubject(studentName) {
  return `${studentName || 'Una persona joven'} ha compartido una oportunidad contigo`;
}

/**
 * "Experiencia requerida: ≥ 3 años", como JobOffer.experienciaRequerida en la
 * app. Las ofertas guardadas antes de que los chips llevaran categoría tienen
 * la experiencia sola ("Al menos 3 años"): es el único chip sin "Categoría: ".
 */
function experienciaRequerida(valor) {
  const v = String(valor ?? '').trim();
  const anos = /^(al menos|más de)\s+(\d+)\s+años?$/i.exec(v);
  const texto = anos
    ? `${anos[1].toLowerCase() === 'al menos' ? '≥' : '>'} ${anos[2]} ${anos[2] === '1' ? 'año' : 'años'}`
    : /^(?:no requerida|sin experiencia)/i.test(v) ? 'Ninguna' : v;
  return `Experiencia requerida: ${texto}`;
}

/**
 * Correo para quien recibe la oportunidad (con su nombre si es una orientadora
 * de YoüthAI). Mismo estilo que el de compartir el QR;
 * todo lo que escribe la persona joven va escapado.
 */
function buildShareEmailHtml({ orientatorName, studentName, opportunity, message }) {
  return opportunityEmailHtml({
    title: shareSubject(studentName),
    greetingName: orientatorName,
    headline: `${studentName || 'Una persona joven'} ha compartido una oportunidad contigo`,
    opportunity,
    message,
  });
}

function teamShareSubject(orientatorName) {
  return `${orientatorName || 'Tu equipo de orientación'} te ha enviado una oportunidad`;
}

/**
 * Correo a la persona joven cuando su equipo de orientación le envía una
 * oportunidad (OS06–OS08): la oferta, el mensaje del equipo y un botón a sus
 * «Recibidas» en la app.
 */
function buildTeamShareEmailHtml({ studentName, orientatorName, opportunity, message, appUrl }) {
  return opportunityEmailHtml({
    title: teamShareSubject(orientatorName),
    greetingName: studentName,
    headline: teamShareSubject(orientatorName),
    opportunity,
    message,
    cta: appUrl ? { label: 'Verla en YoüthAI', url: `${appUrl}/oportunidades?recibidas=1` } : null,
  });
}

function opportunityEmailHtml({ title, greetingName, headline, opportunity, message, cta }) {
  const o = opportunity || {};
  const type = TYPE_LABELS[o.type] || 'Oportunidad';
  const meta = [o.entity, o.location].map((p) => String(p ?? '').trim()).filter(Boolean).join(' · ');
  const decision = (Array.isArray(o.decisionChips) ? o.decisionChips : [])
    .map((c) => String(c ?? '').trim()).filter(Boolean)
    .map((c) => (o.type === 'empleo' && !c.includes(': ') ? experienciaRequerida(c) : c));
  const chips = [...decision, String(o.deadlineChip ?? '').trim()].filter(Boolean);
  const link = safeUrl(o.link);
  const note = cleanMessage(message);
  const ctaUrl = safeUrl(cta?.url);

  const chipsHtml = chips
    .map((c) => `<span style="display:inline-block;border:1px solid #D9DBDE;border-radius:12px;padding:2px 9px;margin:0 6px 6px 0;font-size:12px;color:#383E47;">${escapeHtml(c)}</span>`)
    .join('');

  return `
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1.0" />
      <title>${escapeHtml(title)}</title>
      <link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@400;700&family=Open+Sans:wght@400;700&display=swap" rel="stylesheet" />
    </head>
    <body style="background:#f7fbfc;font-family:'Open Sans',Arial,sans-serif;margin:0;padding:0;">
      <div style="max-width:410px;margin:28px auto;background:#f7fbfc;padding:34px 0 24px;box-sizing:border-box;">
        <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI" style="height:34px;display:block;margin:0 auto 16px;" />
        <h1 style="text-align:center;font:700 1.5rem 'Montserrat',Arial,sans-serif;margin:0 0 6px;">Hola${greetingName ? ` ${escapeHtml(greetingName)}` : ''} 👋🏾</h1>
        <h2 style="text-align:center;font:700 1.15rem 'Montserrat',Arial,sans-serif;margin:0 0 20px;padding:0 24px;">${escapeHtml(headline)}</h2>

        <div style="margin:0 24px 20px;background:#ffffff;border:1px solid #E7E8E9;border-radius:10px;padding:16px;">
          <div style="font-size:12px;font-weight:700;color:#8A5A00;margin-bottom:6px;">${escapeHtml(type)}</div>
          <div style="font-size:15px;font-weight:700;color:#0F1822;margin-bottom:4px;">${escapeHtml(o.title)}</div>
          ${meta ? `<div style="font-size:12px;color:#5A616B;margin-bottom:10px;">${escapeHtml(meta)}</div>` : ''}
          ${chipsHtml ? `<div>${chipsHtml}</div>` : ''}
          ${link ? `<a href="${escapeHtml(link)}" style="display:inline-block;margin-top:8px;font-size:13px;font-weight:700;color:#00688F;">Ver la oportunidad</a>` : ''}
        </div>

        ${note ? `
        <div style="margin:0 24px 20px;font-size:13px;color:#212121;line-height:1.5;">
          <strong>Su mensaje:</strong>
          <div style="margin-top:6px;padding:12px 14px;background:#ffffff;border-left:3px solid #C2410C;border-radius:4px;white-space:pre-wrap;">${escapeHtml(note)}</div>
        </div>` : ''}

        ${ctaUrl ? `
        <div style="text-align:center;margin:0 24px 24px;">
          <a href="${escapeHtml(ctaUrl)}" style="display:inline-block;background:#C2410C;color:#ffffff;font-size:14px;font-weight:700;text-decoration:none;padding:12px 22px;border-radius:24px;">${escapeHtml(cta.label)}</a>
        </div>` : ''}

        <div style="margin:0 24px 32px;font-size:13px;color:#212121;">Un abrazo,</div>
        <div style="border-top:1px solid #e2e3e5;margin:32px 24px 22px;"></div>
        <div style="text-align:center;font-size:12px;color:#757575;margin-bottom:10px;">El equipo de YoüthAI</div>
        <div style="text-align:center;font-size:12px;color:#757575;">Copyright © ${new Date().getFullYear()} YoüthAI | Todos los derechos reservados</div>
      </div>
    </body>
    </html>
  `;
}

module.exports = {
  MAX_MESSAGE,
  experienciaRequerida,
  MAX_SHARES_PER_DAY,
  isValidEmail,
  isValidOpportunityId,
  emailCandidates,
  pickOrientator,
  recipientFor,
  nextShareCount,
  fullName,
  cleanMessage,
  escapeHtml,
  safeUrl,
  shareSubject,
  buildShareEmailHtml,
  teamShareSubject,
  buildTeamShareEmailHtml,
};
