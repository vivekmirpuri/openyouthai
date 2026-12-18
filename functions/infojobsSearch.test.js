const {
  PAGE_SIZE,
  MAX_PAGE,
  buildSearchParams,
  mapSearchResponse,
  mapDetail,
  authHeader,
} = require('./infojobsSearch');

describe('buildSearchParams', () => {
  it('always pins maxResults to the page size and defaults to page 1', () => {
    expect(buildSearchParams({})).toEqual({ maxResults: PAGE_SIZE, page: 1 });
  });

  it('clamps the page into 1..MAX_PAGE', () => {
    expect(buildSearchParams({ page: 0 }).page).toBe(1);
    expect(buildSearchParams({ page: -5 }).page).toBe(1);
    expect(buildSearchParams({ page: 3.7 }).page).toBe(3);
    expect(buildSearchParams({ page: 9999 }).page).toBe(MAX_PAGE);
    expect(buildSearchParams({ page: 'abc' }).page).toBe(1);
  });

  it('keeps only whitelisted params', () => {
    const params = buildSearchParams({
      q: 'diseñador',
      province: 'pontevedra',
      workday: 'completa',
      teleworking: 'hibrido',
      experienceMin: 'no-requerida',
      maxResults: 500,
      state: 'anything',
      evil: 'drop-me',
    });
    expect(params).toEqual({
      q: 'diseñador',
      province: 'pontevedra',
      workday: 'completa',
      teleworking: 'hibrido',
      experienceMin: 'no-requerida',
      maxResults: PAGE_SIZE,
      page: 1,
    });
  });

  it('collapses multi-value filters and drops blanks and duplicates', () => {
    expect(buildSearchParams({ province: ['madrid', ' ', 'madrid', 'barcelona'] }).province)
      .toEqual(['madrid', 'barcelona']);
    expect(buildSearchParams({ province: ['madrid'] }).province).toBe('madrid');
    expect(buildSearchParams({ province: '   ' }).province).toBeUndefined();
  });

  it('rejects an order value outside the documented list', () => {
    expect(buildSearchParams({ order: 'updated-desc' }).order).toBe('updated-desc');
    expect(buildSearchParams({ order: 'DROP TABLE' }).order).toBeUndefined();
  });

  it('only accepts a positive numeric salaryMin', () => {
    expect(buildSearchParams({ salaryMin: '18000' }).salaryMin).toBe(18000);
    expect(buildSearchParams({ salaryMin: -1 }).salaryMin).toBeUndefined();
    expect(buildSearchParams({ salaryMin: 'mucho' }).salaryMin).toBeUndefined();
  });
});

describe('mapSearchResponse', () => {
  it('flattens PD fields and the author, and survives an empty body', () => {
    const mapped = mapSearchResponse({
      totalResults: 18,
      totalPages: 1,
      currentPage: 1,
      pageSize: PAGE_SIZE,
      offers: [{
        id: 'abc',
        title: 'Diseñador/a UX junior',
        author: { name: 'Grupo Ferro', logoUrl: 'https://x/y.png' },
        city: 'Vigo',
        province: { id: 36, value: 'Pontevedra' },
        published: '2026-09-15T08:00:00Z',
        experienceMin: { id: 1, value: 'Sin experiencia' },
        study: { id: 6, value: 'Grado Superior' },
        teleworking: { id: 2, value: 'Híbrido' },
        workDay: { id: 1, value: 'Completa' },
        salaryDescription: '18.000–21.000 € bruto/año',
        link: 'https://infojobs/abc',
      }],
    });

    expect(mapped.totalResults).toBe(18);
    expect(mapped.offers[0]).toEqual({
      id: 'abc',
      title: 'Diseñador/a UX junior',
      company: 'Grupo Ferro',
      companyLogo: 'https://x/y.png',
      city: 'Vigo',
      province: 'Pontevedra',
      published: '2026-09-15T08:00:00Z',
      updated: '',
      experienceMin: 'Sin experiencia',
      study: 'Grado Superior',
      teleworking: 'Híbrido',
      workDay: 'Completa',
      contractType: '',
      salaryDescription: '18.000–21.000 € bruto/año',
      requirementMin: '',
      link: 'https://infojobs/abc',
    });

    expect(mapSearchResponse({})).toEqual({
      offers: [], totalResults: 0, totalPages: 0, currentPage: 1, pageSize: PAGE_SIZE,
    });
  });
});

describe('mapDetail', () => {
  it('builds the three accordion rows of the design', () => {
    const detail = mapDetail({
      id: 'abc',
      title: 'Diseñador/a UX junior',
      description: 'Investigación con usuarios',
      minRequirements: 'Portfolio de proyectos',
      desiredRequirements: 'Manejo de Figma',
      contractType: { value: 'Indefinido' },
      journey: { value: 'Completa' },
      vacancies: 2,
      link: 'https://infojobs/abc',
    });

    expect(detail.functions).toBe('Investigación con usuarios');
    expect(detail.requirements).toBe('Portfolio de proyectos\n\nManejo de Figma');
    expect(detail.conditions).toBe('Indefinido · Completa · 2 vacantes');
  });

  it('leaves the rows empty instead of printing separators when there is no data', () => {
    expect(mapDetail({})).toMatchObject({ functions: '', requirements: '', conditions: '' });
  });

  it("drops InfoJobs' placeholder externalUrlForm", () => {
    expect(mapDetail({ externalUrlForm: 'http://' }).externalUrlForm).toBe('');
    expect(mapDetail({ externalUrlForm: 'no-soy-url' }).externalUrlForm).toBe('');
    expect(mapDetail({ externalUrlForm: 'https://empresa.com/form' }).externalUrlForm)
      .toBe('https://empresa.com/form');
  });
});

describe('authHeader', () => {
  it('encodes clientId:apiKey as Basic base64', () => {
    expect(authHeader('id', 'key')).toBe(`Basic ${Buffer.from('id:key').toString('base64')}`);
  });
});

describe('límites que protegen al cliente y al servidor', () => {
  it('recorta una q larguísima en vez de descartarla (descartarla no filtraría nada)', () => {
    const params = buildSearchParams({ q: 'x'.repeat(500) });
    expect(params.q).toHaveLength(200);
  });

  it('no deja pasar más de 10 valores en un filtro múltiple', () => {
    const province = Array.from({ length: 5000 }, (_, i) => `provincia-${i}`);
    expect(buildSearchParams({ province }).province).toHaveLength(10);
  });

  it('recorta totalPages al techo de páginas que el backend sirve', () => {
    expect(mapSearchResponse({ totalPages: 500, offers: [] }).totalPages).toBe(MAX_PAGE);
    expect(mapSearchResponse({ totalPages: 3, offers: [] }).totalPages).toBe(3);
  });
});
