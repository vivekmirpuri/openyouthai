/**
 * El equipo de orientación en «Oportunidades» (Figma OS01–OS13): la
 * vinculación de cada joven con su equipo, los envíos del equipo y sus copias
 * en Mis oportunidades. Lógica pura, probada sin desplegar; index.js y
 * scripts/backfillParticipantes.js solo leen y escriben Firestore.
 *
 *   proyectos/{proyecto}/ambitos/{ambitoId}/participantes/{uid}
 *   proyectos/{proyecto}/ambitos/{ambitoId}/envios/{grupo}
 */
const { cleanMessage, safeUrl } = require('./shareOpportunity');

const PROYECTOS_CON_EQUIPO = ['impulsa_centros', 'impulsa_empleo_joven'];
const ESTADOS = ['sin_solicitar', 'solicitada', 'denegada', 'descartada'];
const INACTIVAS = ['denegada', 'descartada'];
const DIAS_INACTIVAS = 90;
const DIA_MS = 24 * 60 * 60 * 1000;
const MAX_DESTINATARIOS = 50;
const MAX_ENVIADOS_POR_DIA = 200;

// Ids que llegan de la app (uids, grupo, oferta de InfoJobs): sin "/" ni ".".
const ID_RE = /^[A-Za-z0-9_-]{1,128}$/;
// La ruta que compartirOportunidad deja en `envio`; el joven puede escribir otra.
const RUTA_ENVIO_RE = /^proyectos\/[^/]+\/ambitos\/[^/]+\/envios\/[^/]+$/;

const texto = (v) => (typeof v === 'string' ? v : '');

// ---- Ámbitos ----

/** Proyecto con equipo + centro o municipio que sirva de id de documento. */
function ambito(proyecto, ambitoId) {
  const valido = PROYECTOS_CON_EQUIPO.includes(proyecto)
    && typeof ambitoId === 'string' && /^[^/]{1,300}$/.test(ambitoId) && !/^\.\.?$/.test(ambitoId);
  return valido ? { proyecto, ambitoId } : null;
}

/** Centros (impulsa_centros) o municipio (impulsa_empleo_joven) del perfil. */
function idsDeAmbito(user) {
  const ids = user.proyecto === 'impulsa_centros' ? user.centroIds : [user.municipioId];
  return Array.isArray(ids) ? ids : [];
}

/** El de un/a joven: su (primer) centro o su municipio. Null sin equipo o de baja. */
function ambitoDelJoven(user) {
  if (!user || user.role !== 'Joven' || user.removed === true) return null;
  return ambito(user.proyecto, idsDeAmbito(user)[0]);
}

/** Los de un/a orientador/a, como los comprueba firestore.rules (esDelEquipo). */
function ambitosDelOrientador(user) {
  if (!user || user.role !== 'Orientador') return [];
  return [...new Set(idsDeAmbito(user))].map((id) => ambito(user.proyecto, id)).filter(Boolean);
}

const enAmbitos = (a, ambitos) =>
  !!a && ambitos.some((m) => m.proyecto === a.proyecto && m.ambitoId === a.ambitoId);

const rutaAmbito = (a) => `proyectos/${a.proyecto}/ambitos/${a.ambitoId}`;
const rutaParticipante = (a, uid) => `${rutaAmbito(a)}/participantes/${uid}`;
const rutaEnvio = (a, grupo) => `${rutaAmbito(a)}/envios/${grupo}`;
/** Doc del catálogo con el nombre del ámbito. */
const catalogoDelAmbito = (a) => `${a.proyecto === 'impulsa_centros' ? 'centros' : 'municipios'}/${a.ambitoId}`;

// ---- Fechas y estados de las oportunidades ----

/** Timestamp de Firestore, Date o texto ISO (como los guarda la app) a Date. */
function aFecha(valor) {
  if (valor && typeof valor.toDate === 'function') return valor.toDate();
  const fecha = valor instanceof Date ? valor : (typeof valor === 'string' && valor ? new Date(valor) : null);
  return fecha && !Number.isNaN(fecha.getTime()) ? fecha : null;
}

/** Como OpportunityStatus.fromData en la app: las de antes solo tenían `discarded`. */
function estadoOportunidad(data) {
  if (ESTADOS.includes(data?.status)) return data.status;
  return data?.discarded === true ? 'descartada' : 'sin_solicitar';
}

/** Solo las activas: el equipo no ve las Denegadas ni las Descartadas. */
function contadoresOportunidades(lista) {
  const c = { total: 0, solicitadas: 0, enviadas: 0, solicitadasEnviadas: 0 };
  for (const o of lista) {
    if (INACTIVAS.includes(estadoOportunidad(o))) continue;
    const solicitada = estadoOportunidad(o) === 'solicitada';
    const enviada = o.enviadaPorEquipo === true;
    c.total += 1;
    if (solicitada) c.solicitadas += 1;
    if (enviada) c.enviadas += 1;
    if (solicitada && enviada) c.solicitadasEnviadas += 1;
  }
  return c;
}

/** Lo último que se guardó o cambió de estado; null si no hay fechas. */
function ultimaActividad(lista) {
  const ms = lista.flatMap((o) => [aFecha(o.savedAt), aFecha(o.statusAt)]).filter(Boolean).map((d) => d.getTime());
  return ms.length ? new Date(Math.max(...ms)) : null;
}

/** «Las inactivas se guardan 90 días». Sin fecha legible no se borra nada. */
function debePurgarse(data, ahora) {
  if (!data || !INACTIVAS.includes(estadoOportunidad(data))) return false;
  const desde = aFecha(data.statusAt) || aFecha(data.discardedAt);
  return !!desde && ahora.getTime() - desde.getTime() > DIAS_INACTIVAS * DIA_MS;
}

/**
 * Ruta del envío cuyo `destinatarios.{uid}` refleja este cambio: solo si cambió
 * el estado de una oportunidad que ya existía (la copia nace con el suyo).
 */
function envioACambiar(antes, despues, ambitoActual) {
  if (!antes || !despues || estadoOportunidad(antes) === estadoOportunidad(despues)) return null;
  const valida = typeof despues.envio === 'string' && RUTA_ENVIO_RE.test(despues.envio);
  // Solo envíos de su equipo de ahora: el de antes dejó de verle (P-J10).
  return valida && ambitoActual && despues.envio.startsWith(`${rutaAmbito(ambitoActual)}/envios/`)
    ? despues.envio
    : null;
}

// ---- Vinculación (participante) ----

/** Lo que la vinculación copia del perfil del joven; el estado no se toca aquí. */
function perfilParticipante(uid, user, a, ambitoNombre, ambitoProvincia = '') {
  return {
    uid,
    nombre: texto(user.name),
    apellidos: texto(user.surnames),
    email: texto(user.email),
    nacimiento: aFecha(user.birthdate),
    proyecto: a.proyecto,
    ambitoId: a.ambitoId,
    ambitoNombre,
    ambitoProvincia, // «Impulsa Centros · A Coruña · 12 participantes» (OS06)
    place: texto(user.place),
    situacion: texto(user.situacion),
    situacionOtra: texto(user.situacionOtra),
    objetivo: texto(user.objetivo),
    objetivoOtro: texto(user.objetivoOtro),
    equipoVeOportunidades: user.equipoVeOportunidades === true,
  };
}

/** Igual antes y después = el cambio en users/{uid} no toca la vinculación. */
function claveParticipante(uid, user) {
  const a = ambitoDelJoven(user);
  return a ? JSON.stringify(perfilParticipante(uid, user, a, '')) : '';
}

/** Vinculación nueva: pendiente, con los contadores de lo que ya tenga guardado. */
function participanteNuevo(perfil, user, oportunidades, ahora) {
  const registradoEl = aFecha(user.createDate) || ahora;
  return {
    ...perfil,
    registradoEl,
    estado: 'pendiente',
    estadoEl: ahora,
    estadoPor: null,
    estadoPorNombre: null,
    vinculadaDesde: null,
    oportunidades: contadoresOportunidades(oportunidades),
    ultimaActividad: ultimaActividad(oportunidades) || registradoEl,
  };
}

const CAMPOS_ESTADO = ['estado', 'estadoEl', 'estadoPor', 'estadoPorNombre', 'vinculadaDesde'];

/**
 * Mi perfil (P-J10, P-J17): al cambiar de centro o municipio la nueva
 * vinculación guarda la de antes en `anterior`. Si el/la joven cancela la
 * solicitud pendiente (vuelve al ámbito de `anterior`), se restaura su estado:
 * ese equipo le ve otra vez sin tener que aceptarle.
 */
function participanteTrasCambio(nueva, previa, rutaPrevia, rutaNueva) {
  if (!previa) return nueva;
  const anterior = previa.anterior;
  if (previa.estado === 'pendiente' && anterior?.ruta === rutaNueva) {
    const restaurada = { ...nueva };
    for (const campo of CAMPOS_ESTADO) restaurada[campo] = anterior[campo] ?? null;
    return restaurada;
  }
  const guardada = { ruta: rutaPrevia };
  for (const campo of ['proyecto', 'ambitoId', 'ambitoNombre', 'place', ...CAMPOS_ESTADO]) {
    guardada[campo] = previa[campo] ?? null;
  }
  return { ...nueva, anterior: guardada };
}

// ---- compartirOportunidad ----

// Campos de una oportunidad guardada que viajan en un envío
// (SavedOpportunity.toMap, toSavedOpportunity de ofertas y formaciones, y el
// contrato), con su largo máximo.
const TEXTOS = {
  source: 40,
  customType: 60,
  title: 300,
  entity: 200,
  location: 200,
  deadlineChip: 120,
  deadline: 60,
  deadlineAt: 60,
  description: 10000,
};
const TIPOS = ['empleo', 'formacion', 'personalizada'];
const MAX_URL = 2000;

const corto = (v, max) => (typeof v === 'string' ? v.trim().slice(0, max) : '');
const lista = (v, max) => (Array.isArray(v) ? v.slice(0, max) : []);
// Un enlace cortado ya no lleva a ningún sitio: si es demasiado largo, fuera.
function enlace(v) {
  const url = safeUrl(typeof v === 'string' ? v : '');
  return url.length <= MAX_URL ? url : '';
}

/**
 * La oportunidad de un envío: solo campos conocidos, textos acortados y enlaces
 * http(s). Null si no tiene título o es de InfoJobs sin id de oferta.
 */
function sanearOportunidad(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const o = { type: TIPOS.includes(raw.type) ? raw.type : 'personalizada' };
  for (const [campo, max] of Object.entries(TEXTOS)) {
    const valor = corto(raw[campo], max);
    if (valor) o[campo] = valor;
  }
  for (const campo of ['link', 'externalUrl']) {
    const url = enlace(raw[campo]);
    if (url) o[campo] = url;
  }
  if (typeof raw.offerId === 'string' && ID_RE.test(raw.offerId)) o.offerId = raw.offerId;
  if (raw.remindBeforeDeadline === true) o.remindBeforeDeadline = true;

  const chips = lista(raw.decisionChips, 20).map((c) => corto(c, 120)).filter(Boolean);
  const filas = lista(raw.detailRows, 20)
    .map((f) => ({ label: corto(f?.label, 100), value: corto(f?.value, 5000) }))
    .filter((f) => f.label && f.value);
  const links = lista(raw.links, 10)
    .map((l) => ({ label: corto(l?.label, 100), url: enlace(l?.url) }))
    .filter((l) => l.label && l.url);
  if (chips.length) o.decisionChips = chips;
  if (filas.length) o.detailRows = filas;
  if (links.length) o.links = links;

  if (!o.title || (o.source === 'infojobs' && !o.offerId)) return null;
  return o;
}

/**
 * Entrada de compartirOportunidad, validada: `{ error }` si algo no vale. Con
 * `grupo` («Compartir con más») vale la oportunidad ya enviada, no la que llega.
 */
function leerEnvio(data) {
  const d = data && typeof data === 'object' ? data : {};
  const ids = d.destinatarios;
  if (!Array.isArray(ids) || ids.length < 1 || ids.length > MAX_DESTINATARIOS) {
    return { error: `Elige entre 1 y ${MAX_DESTINATARIOS} participantes.` };
  }
  if (!ids.every((id) => typeof id === 'string' && ID_RE.test(id))) {
    return { error: 'Alguna de las personas elegidas no es válida.' };
  }
  const grupo = d.grupo ?? null;
  if (grupo !== null && !(typeof grupo === 'string' && ID_RE.test(grupo))) {
    return { error: 'No encontramos ese envío.' };
  }
  if (d.mensaje != null && typeof d.mensaje !== 'string') {
    return { error: 'El mensaje no es válido.' };
  }
  const oportunidad = grupo ? null : sanearOportunidad(d.oportunidad);
  if (!grupo && !oportunidad) {
    return { error: 'La oportunidad no es válida: revisa que tenga título.' };
  }
  return { destinatarios: [...new Set(ids)], grupo, mensaje: cleanMessage(d.mensaje), oportunidad };
}

/** Un doc de envío por ámbito: los destinatarios juntos por el suyo. */
function agruparPorAmbito(destinatarios) {
  const grupos = new Map();
  for (const d of destinatarios) {
    const clave = rutaAmbito(d.ambito);
    if (!grupos.has(clave)) grupos.set(clave, { ambito: d.ambito, destinatarios: [] });
    grupos.get(clave).destinatarios.push(d);
  }
  return [...grupos.values()];
}

/**
 * «Compartir con más»: los docs del grupo en los ámbitos de quien llama. Tiene
 * que haber alguno y todos ser suyos; el primero da la oportunidad, la fecha y
 * el mensaje del envío.
 */
function envioDelGrupo(docs, uid) {
  const existentes = docs.filter(Boolean);
  if (!existentes.length) return { error: 'not-found' };
  if (existentes.some((d) => d.enviadaPor !== uid)) return { error: 'permission-denied' };
  return { base: existentes[0] };
}

/**
 * Ya le llegó del equipo en otro envío: no se le vuelve a mandar, para no
 * duplicarla ni cambiar el envío que sigue su estado.
 */
const yaRecibida = (copia) => typeof copia?.envio === 'string' && copia.envio !== '';

/** La de InfoJobs se junta con la misma oferta si ya la tenía; las demás, una por envío. */
const idCopia = (oportunidad, grupo) =>
  (oportunidad.source === 'infojobs' && oportunidad.offerId ? oportunidad.offerId : `envio_${grupo}`);

/** De dónde viene la copia («Recibidas»). `ahora`: la marca de tiempo del servidor. */
function origenCopia({ ruta, uid, nombre, ahora, mensaje }) {
  return {
    // Sin dato de género en el perfil: «orientador/a» (lenguaje inclusivo, nota del 23 oct).
    originLabel: nombre ? `Recibida de ${nombre} · orientador/a` : 'Recibida de tu equipo de orientación',
    isNew: true,
    envio: ruta,
    enviadaPorEquipo: true,
    enviadaPor: uid,
    enviadaPorNombre: nombre,
    enviadaEl: ahora,
    ...(mensaje ? { mensajeEquipo: mensaje } : {}),
  };
}

const MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const DIA_EN_MADRID = new Intl.DateTimeFormat('en-US', {
  timeZone: 'Europe/Madrid', day: 'numeric', month: 'numeric', year: 'numeric',
});

/** «3 sep 2026», el día en España (JobOffer.formatShortDate en la app). */
function fechaCorta(fecha) {
  const p = Object.fromEntries(DIA_EN_MADRID.formatToParts(fecha).map(({ type, value }) => [type, value]));
  return `${p.day} ${MESES[p.month - 1]} ${p.year}`;
}

/**
 * Copia nueva al final de su lista (como _guardarAlFinal en la app), con la
 * línea y el pie de «Recibida de orientador/a» (Figma 14f). `ahora`: la marca
 * del servidor; `enviadaEl`: el mismo momento como Date, para los textos.
 */
function copiaNueva(oportunidad, origen, order, ahora, enviadaEl) {
  const dia = fechaCorta(enviadaEl);
  return {
    ...oportunidad,
    contextLabel: `Guardado el ${dia}`,
    footer: `Recibida de ${origen.enviadaPorNombre || 'tu equipo de orientación'} el ${dia}`,
    status: 'sin_solicitar',
    statusAt: '',
    savedAt: ahora,
    order,
    ...origen,
  };
}

/** destinatarios.{uid} de un envío. */
const destinatarioEnvio = (participante, estado, ahora) => ({
  nombre: texto(participante?.nombre),
  apellidos: texto(participante?.apellidos),
  estado,
  estadoEl: ahora,
});

/** Doc de envío de un ámbito; `destinatarios` ya es { uid: destinatarioEnvio }. */
function envioNuevo({ grupo, uid, nombre, enviadaEl, oportunidad, mensaje, destinatarios }) {
  return {
    grupo,
    enviadaPor: uid,
    enviadaPorNombre: nombre,
    enviadaEl,
    oportunidad,
    ...(mensaje ? { mensaje } : {}),
    destinatarios,
  };
}

module.exports = {
  INACTIVAS,
  MAX_DESTINATARIOS,
  MAX_ENVIADOS_POR_DIA,
  ambitoDelJoven,
  ambitosDelOrientador,
  enAmbitos,
  rutaParticipante,
  rutaEnvio,
  catalogoDelAmbito,
  aFecha,
  estadoOportunidad,
  contadoresOportunidades,
  debePurgarse,
  envioACambiar,
  perfilParticipante,
  claveParticipante,
  participanteNuevo,
  participanteTrasCambio,
  sanearOportunidad,
  leerEnvio,
  agruparPorAmbito,
  envioDelGrupo,
  yaRecibida,
  idCopia,
  origenCopia,
  fechaCorta,
  copiaNueva,
  destinatarioEnvio,
  envioNuevo,
};
