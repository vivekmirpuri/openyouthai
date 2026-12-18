/**
 * Lógica pura del buscador de empleo de InfoJobs (API v9 /offer, v7 /offer/{id}).
 * Se mantiene fuera de index.js para poder testearla sin desplegar.
 *
 * Doc: https://developer.infojobs.net/documentation/operation/offer-list-9.xhtml
 *      https://developer.infojobs.net/documentation/operation/offer-get-7.xhtml
 */

const SEARCH_URL = 'https://api.infojobs.net/api/9/offer';
const DETAIL_URL = 'https://api.infojobs.net/api/7/offer';

// Solo estos parámetros llegan a InfoJobs. Cualquier otra clave que mande el
// cliente se descarta (evita que se cuelen params no previstos en la query).
const MULTI_PARAMS = ['province', 'city', 'workday', 'teleworking', 'experienceMin', 'study', 'contractType'];
const SINGLE_PARAMS = ['q', 'order', 'salaryMin'];

// El cliente pinta 40 y guarda 40 en la recámara: una página = una tanda.
const PAGE_SIZE = 40;
const MAX_PAGE = 40; // 1.600 ofertas; más allá InfoJobs deja de ser útil

/** Valores permitidos para `order` (doc: allowed values del parámetro order). */
const ALLOWED_ORDERS = [
  'updated', 'updated-desc', 'title', 'title-desc',
  'city', 'city-desc', 'author', 'author-desc',
  'relevancia-desc', 'applicants-asc',
];

function cleanString(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length > 0 && trimmed.length <= 200 ? trimmed : null;
}

/** Recorta una cadena al máximo aceptado en vez de tirarla. */
function truncate(value, max = 200) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed.slice(0, max) : null;
}

const MAX_LIST_VALUES = 10;

/** Normaliza a array de strings limpias, descartando vacíos y duplicados. */
function cleanList(value) {
  const raw = Array.isArray(value) ? value : [value];
  const out = [];
  // Se corta dentro del bucle: la entrada viene del cliente y recorrerla
  // entera para quedarse con 10 valores es trabajo regalado.
  for (const item of raw) {
    if (out.length >= MAX_LIST_VALUES) break;
    const clean = cleanString(item);
    if (clean && !out.includes(clean)) out.push(clean);
  }
  return out;
}

/**
 * Construye los query params de /offer a partir de lo que manda el cliente.
 * Siempre devuelve state/maxResults/page saneados.
 */
function buildSearchParams(data = {}) {
  const params = { maxResults: PAGE_SIZE };

  for (const key of SINGLE_PARAMS) {
    // Una `q` demasiado larga se recorta, nunca se descarta: sin ella la
    // búsqueda devolvería el catálogo entero como si no se hubiera filtrado.
    const value = key === 'salaryMin'
        ? data[key]
        : (key === 'q' ? truncate(data[key]) : cleanString(data[key]));
    if (key === 'salaryMin') {
      const salary = Number(value);
      if (Number.isFinite(salary) && salary > 0) params.salaryMin = Math.floor(salary);
    } else if (value) {
      if (key === 'order' && !ALLOWED_ORDERS.includes(value)) continue;
      params[key] = value;
    }
  }

  for (const key of MULTI_PARAMS) {
    if (data[key] === undefined || data[key] === null) continue;
    const values = cleanList(data[key]);
    if (values.length) params[key] = values.length === 1 ? values[0] : values;
  }

  const page = Number(data.page);
  params.page = Number.isFinite(page) ? Math.min(Math.max(Math.floor(page), 1), MAX_PAGE) : 1;

  return params;
}

/** Valor legible de un campo PD ({id, value}) de InfoJobs. */
function pdValue(pd) {
  if (!pd) return '';
  if (typeof pd === 'string') return pd;
  return pd.value || '';
}

/** Aplana una oferta del listado a lo que pinta la tarjeta de resultado. */
function mapOffer(offer = {}) {
  return {
    id: offer.id || '',
    title: offer.title || '',
    company: offer.author?.name || '',
    companyLogo: offer.author?.logoUrl || '',
    city: offer.city || '',
    province: pdValue(offer.province),
    published: offer.published || '',
    updated: offer.updated || '',
    experienceMin: pdValue(offer.experienceMin),
    study: pdValue(offer.study),
    teleworking: pdValue(offer.teleworking),
    workDay: pdValue(offer.workDay),
    contractType: pdValue(offer.contractType),
    salaryDescription: offer.salaryDescription || '',
    requirementMin: offer.requirementMin || '',
    link: offer.link || '',
  };
}

/** Normaliza la respuesta completa del listado. */
function mapSearchResponse(body = {}) {
  const offers = Array.isArray(body.offers) ? body.offers : [];
  return {
    offers: offers.map(mapOffer),
    totalResults: body.totalResults ?? 0,
    // Recortado a MAX_PAGE porque buildSearchParams clava ahí la página: si se
    // devolviera el total real, el cliente seguiría pidiendo páginas que este
    // servidor sirve siempre como la 40.
    totalPages: Math.min(body.totalPages ?? 0, MAX_PAGE),
    currentPage: body.currentPage ?? 1,
    pageSize: body.pageSize ?? PAGE_SIZE,
  };
}

/**
 * Aplana el detalle (/offer/{id}) a las filas del acordeón del diseño:
 * Funciones · Requisitos · Condiciones + enlace oficial.
 */
function mapDetail(offer = {}) {
  const conditions = [
    pdValue(offer.contractType),
    pdValue(offer.journey),
    offer.vacancies ? `${offer.vacancies} vacantes` : '',
  ].filter(Boolean);

  const requirements = [offer.minRequirements, offer.desiredRequirements]
    .map((value) => (value || '').trim())
    .filter(Boolean);

  return {
    id: offer.id || '',
    title: offer.title || '',
    functions: offer.description || '',
    requirements: requirements.join('\n\n'),
    conditions: conditions.join(' · '),
    studiesMin: pdValue(offer.studiesMin),
    experienceMin: pdValue(offer.experienceMin),
    link: offer.link || '',
    // InfoJobs devuelve literalmente 'http://' cuando no hay formulario externo.
    externalUrlForm: isUsableUrl(offer.externalUrlForm) ? offer.externalUrlForm : '',
  };
}

/** true solo si la cadena es una URL http(s) con host real. */
function isUsableUrl(value) {
  if (typeof value !== 'string') return false;
  try {
    const url = new URL(value.trim());
    return (url.protocol === 'http:' || url.protocol === 'https:') && url.hostname.includes('.');
  } catch {
    return false;
  }
}

/** Cabecera Basic de InfoJobs (clientId:apiKey en base64). */
function authHeader(clientId, apiKey) {
  return `Basic ${Buffer.from(`${clientId}:${apiKey}`).toString('base64')}`;
}

module.exports = {
  SEARCH_URL,
  DETAIL_URL,
  PAGE_SIZE,
  MAX_PAGE,
  ALLOWED_ORDERS,
  buildSearchParams,
  truncate,
  mapOffer,
  mapSearchResponse,
  mapDetail,
  authHeader,
};
