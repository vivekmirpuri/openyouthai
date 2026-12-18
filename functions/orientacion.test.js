const o = require('./orientacion');

const ts = (iso) => ({ toDate: () => new Date(iso) }); // como un Timestamp de Firestore
const DIA = 24 * 60 * 60 * 1000;

const lucia = {
  role: 'Joven',
  name: 'Lucía',
  surnames: 'García López',
  email: 'lucia@gmail.com',
  birthdate: ts('2008-05-04T00:00:00Z'),
  createDate: ts('2026-09-01T10:00:00Z'),
  place: 'Galicia',
  proyecto: 'impulsa_centros',
  centroIds: ['ies-zalaeta-a-coruna'],
  situacion: 'Estudio',
  objetivo: 'Otro',
  objetivoOtro: 'Encontrar prácticas',
  vocacionalCards: [{ id: 'x' }],
};

describe('ámbitos (equipo de orientación)', () => {
  test('el del joven: su centro o su municipio', () => {
    expect(o.ambitoDelJoven(lucia)).toEqual({ proyecto: 'impulsa_centros', ambitoId: 'ies-zalaeta-a-coruna' });
    expect(o.ambitoDelJoven({ role: 'Joven', proyecto: 'impulsa_empleo_joven', municipioId: 'vigo-pontevedra', centroIds: ['c'] }))
      .toEqual({ proyecto: 'impulsa_empleo_joven', ambitoId: 'vigo-pontevedra' });
  });

  test('sin equipo: sin proyecto, de baja, sin centro o no es joven', () => {
    expect(o.ambitoDelJoven({ ...lucia, proyecto: 'ninguno' })).toBeNull();
    expect(o.ambitoDelJoven({ ...lucia, removed: true })).toBeNull();
    expect(o.ambitoDelJoven({ ...lucia, centroIds: [] })).toBeNull();
    expect(o.ambitoDelJoven({ ...lucia, centroIds: 'c1' })).toBeNull();
    expect(o.ambitoDelJoven({ ...lucia, role: 'Orientador' })).toBeNull();
    expect(o.ambitoDelJoven({ ...lucia, centroIds: ['a/b'] })).toBeNull(); // no es un id de documento
    expect(o.ambitoDelJoven({ ...lucia, centroIds: ['..'] })).toBeNull();
    expect(o.ambitoDelJoven(undefined)).toBeNull();
  });

  test('los del orientador: cada centro de su proyecto, o su municipio', () => {
    const marta = { role: 'Orientador', proyecto: 'impulsa_centros', centroIds: ['c1', 'c2', 'c1'], municipioId: 'm1' };
    expect(o.ambitosDelOrientador(marta)).toEqual([
      { proyecto: 'impulsa_centros', ambitoId: 'c1' },
      { proyecto: 'impulsa_centros', ambitoId: 'c2' },
    ]);
    expect(o.ambitosDelOrientador({ ...marta, proyecto: 'impulsa_empleo_joven' }))
      .toEqual([{ proyecto: 'impulsa_empleo_joven', ambitoId: 'm1' }]);
    expect(o.ambitosDelOrientador({ ...marta, proyecto: 'ninguno' })).toEqual([]);
    expect(o.ambitosDelOrientador({ ...marta, role: 'Joven' })).toEqual([]);
    expect(o.ambitosDelOrientador(undefined)).toEqual([]);
  });

  test('mismo proyecto y mismo id', () => {
    const mios = o.ambitosDelOrientador({ role: 'Orientador', proyecto: 'impulsa_centros', centroIds: ['c1'] });
    expect(o.enAmbitos({ proyecto: 'impulsa_centros', ambitoId: 'c1' }, mios)).toBe(true);
    expect(o.enAmbitos({ proyecto: 'impulsa_empleo_joven', ambitoId: 'c1' }, mios)).toBe(false);
    expect(o.enAmbitos(null, mios)).toBe(false);
  });

  test('rutas y catálogo del nombre', () => {
    const c = { proyecto: 'impulsa_centros', ambitoId: 'c1' };
    const m = { proyecto: 'impulsa_empleo_joven', ambitoId: 'm1' };
    expect(o.rutaParticipante(c, 'u1')).toBe('proyectos/impulsa_centros/ambitos/c1/participantes/u1');
    expect(o.rutaEnvio(m, 'g1')).toBe('proyectos/impulsa_empleo_joven/ambitos/m1/envios/g1');
    expect(o.catalogoDelAmbito(c)).toBe('centros/c1');
    expect(o.catalogoDelAmbito(m)).toBe('municipios/m1');
  });
});

describe('fechas y estados de las oportunidades', () => {
  test('Timestamp, Date o ISO de la app (con microsegundos)', () => {
    expect(o.aFecha(ts('2026-01-02T03:04:05Z')).toISOString()).toBe('2026-01-02T03:04:05.000Z');
    expect(o.aFecha(new Date(0)).getTime()).toBe(0);
    expect(o.aFecha('2026-07-01T10:20:30.123456Z').toISOString()).toBe('2026-07-01T10:20:30.123Z');
    expect(o.aFecha('')).toBeNull();
    expect(o.aFecha('ayer')).toBeNull();
    expect(o.aFecha(null)).toBeNull();
  });

  test('estado como lo lee la app, también las de antes con `discarded`', () => {
    expect(o.estadoOportunidad({ status: 'solicitada' })).toBe('solicitada');
    expect(o.estadoOportunidad({ discarded: true })).toBe('descartada');
    expect(o.estadoOportunidad({ status: 'sin_solicitar', discarded: true })).toBe('sin_solicitar'); // reactivada
    expect(o.estadoOportunidad({ status: 'rara' })).toBe('sin_solicitar');
    expect(o.estadoOportunidad(undefined)).toBe('sin_solicitar');
  });

  test('contadores: solo las activas, solicitadas, enviadas y solicitadas de las enviadas', () => {
    expect(o.contadoresOportunidades([
      { status: 'solicitada' },
      { status: 'solicitada', enviadaPorEquipo: true },
      { status: 'sin_solicitar', enviadaPorEquipo: true },
      { discarded: true },
      { status: 'denegada', enviadaPorEquipo: true },
    ])).toEqual({ total: 3, solicitadas: 2, enviadas: 2, solicitadasEnviadas: 1 });
    expect(o.contadoresOportunidades([])).toEqual({ total: 0, solicitadas: 0, enviadas: 0, solicitadasEnviadas: 0 });
  });

  describe('inactivas: se borran a los 90 días', () => {
    const ahora = new Date('2026-10-23T03:30:00Z');
    const hace = (dias) => new Date(ahora.getTime() - dias * DIA).toISOString();

    test('denegadas y descartadas de hace más de 90 días', () => {
      expect(o.debePurgarse({ status: 'denegada', statusAt: hace(91) }, ahora)).toBe(true);
      expect(o.debePurgarse({ status: 'descartada', statusAt: ts(hace(120)) }, ahora)).toBe(true);
      expect(o.debePurgarse({ status: 'descartada', statusAt: hace(89) }, ahora)).toBe(false);
      expect(o.debePurgarse({ status: 'descartada', statusAt: hace(90) }, ahora)).toBe(false);
    });

    test('las de antes: discarded + discardedAt', () => {
      expect(o.debePurgarse({ discarded: true, discardedAt: hace(100) }, ahora)).toBe(true);
      expect(o.debePurgarse({ discarded: true, statusAt: '', discardedAt: hace(100) }, ahora)).toBe(true);
      expect(o.debePurgarse({ discarded: true, discardedAt: hace(10) }, ahora)).toBe(false);
    });

    test('las activas y las que no tienen fecha se quedan', () => {
      expect(o.debePurgarse({ status: 'solicitada', statusAt: hace(200) }, ahora)).toBe(false);
      expect(o.debePurgarse({ status: 'sin_solicitar', statusAt: '', discarded: true, discardedAt: hace(200) }, ahora))
        .toBe(false);
      expect(o.debePurgarse({ status: 'denegada', statusAt: '' }, ahora)).toBe(false);
      expect(o.debePurgarse({ status: 'denegada', statusAt: 'no es fecha' }, ahora)).toBe(false);
      expect(o.debePurgarse(undefined, ahora)).toBe(false);
    });
  });

  describe('el estado del joven en el envío del equipo', () => {
    const envio = 'proyectos/impulsa_centros/ambitos/c1/envios/g1';
    const c1 = { proyecto: 'impulsa_centros', ambitoId: 'c1' };

    test('solo si cambia el estado de una copia que ya existía', () => {
      expect(o.envioACambiar({ status: 'sin_solicitar', envio }, { status: 'solicitada', envio }, c1)).toBe(envio);
      expect(o.envioACambiar({ status: 'sin_solicitar', envio }, { status: 'sin_solicitar', envio, isNew: false }, c1))
        .toBeNull();
      expect(o.envioACambiar(undefined, { status: 'sin_solicitar', envio })).toBeNull(); // la crea la función
      expect(o.envioACambiar({ status: 'solicitada', envio }, undefined, c1)).toBeNull(); // borrada
      expect(o.envioACambiar({ status: 'solicitada' }, { status: 'denegada' }, c1)).toBeNull(); // no es recibida
    });

    test('las de antes con `discarded` cuentan como descartada', () => {
      expect(o.envioACambiar({ discarded: true, envio }, { discarded: true, status: 'sin_solicitar', envio }, c1))
        .toBe(envio);
      expect(o.envioACambiar({ status: 'descartada', envio }, { discarded: true, envio }, c1)).toBeNull();
    });

    test('no se fía de una ruta escrita a mano', () => {
      const cambio = (ruta) => o.envioACambiar({ status: 'sin_solicitar' }, { status: 'solicitada', envio: ruta }, c1);
      expect(cambio('users/otro')).toBeNull();
      expect(cambio('proyectos/p/ambitos/a/envios/g/x/y')).toBeNull();
      expect(cambio(42)).toBeNull();
    });

    test('solo envíos de su equipo de ahora: el de antes ya no le ve', () => {
      const cambio = (ambito) => o.envioACambiar({ status: 'sin_solicitar', envio }, { status: 'solicitada', envio }, ambito);
      expect(cambio(c1)).toBe(envio);
      expect(cambio({ proyecto: 'impulsa_centros', ambitoId: 'c2' })).toBeNull();
      expect(cambio(null)).toBeNull();
    });
  });
});

describe('vinculación (participante)', () => {
  const amb = { proyecto: 'impulsa_centros', ambitoId: 'ies-zalaeta-a-coruna' };

  test('copia el perfil, con la fecha de nacimiento como fecha', () => {
    expect(o.perfilParticipante('lucia', lucia, amb, 'IES Zalaeta')).toEqual({
      uid: 'lucia',
      nombre: 'Lucía',
      apellidos: 'García López',
      email: 'lucia@gmail.com',
      nacimiento: new Date('2008-05-04T00:00:00Z'),
      proyecto: 'impulsa_centros',
      ambitoId: 'ies-zalaeta-a-coruna',
      ambitoNombre: 'IES Zalaeta',
      ambitoProvincia: '',
      place: 'Galicia',
      situacion: 'Estudio',
      situacionOtra: '',
      objetivo: 'Otro',
      objetivoOtro: 'Encontrar prácticas',
      equipoVeOportunidades: false,
    });
    const conTexto = o.perfilParticipante('lucia', { ...lucia, birthdate: '2008-05-04T00:00:00.000Z' }, amb, '');
    expect(conTexto.nacimiento).toEqual(new Date('2008-05-04T00:00:00Z'));
    expect(o.perfilParticipante('x', { role: 'Joven' }, amb, '').nacimiento).toBeNull();
    expect(o.perfilParticipante('lucia', lucia, amb, 'IES Zalaeta', 'A Coruña').ambitoProvincia).toBe('A Coruña');
  });

  test('solo los cambios de perfil, permiso o ámbito tocan la vinculación', () => {
    const clave = (u) => o.claveParticipante('lucia', u);
    expect(clave({ ...lucia, vocacionalCards: [], welcomeMessageCount: 3 })).toBe(clave(lucia));
    expect(clave({ ...lucia, equipoVeOportunidades: true })).not.toBe(clave(lucia));
    expect(clave({ ...lucia, centroIds: ['otro'] })).not.toBe(clave(lucia));
    expect(clave({ ...lucia, name: 'Lu' })).not.toBe(clave(lucia));
    expect(clave({ ...lucia, proyecto: 'ninguno' })).toBe('');
    expect(clave(undefined)).toBe('');
  });

  test('nueva: pendiente, registrada al darse de alta y con lo que ya tenía', () => {
    const ahora = new Date('2026-10-23T12:00:00Z');
    const perfil = o.perfilParticipante('lucia', lucia, amb, 'IES Zalaeta');
    const nueva = o.participanteNuevo(perfil, lucia, [
      { status: 'solicitada', savedAt: ts('2026-10-01T00:00:00Z') },
      { status: 'denegada', savedAt: ts('2026-09-05T00:00:00Z'), statusAt: '2026-10-10T08:00:00.000' },
    ], ahora);
    expect(nueva).toMatchObject({
      ...perfil,
      registradoEl: new Date('2026-09-01T10:00:00Z'),
      estado: 'pendiente',
      estadoEl: ahora,
      estadoPor: null,
      estadoPorNombre: null,
      vinculadaDesde: null,
      oportunidades: { total: 1, solicitadas: 1, enviadas: 0, solicitadasEnviadas: 0 },
    });
    expect(nueva.ultimaActividad).toEqual(new Date('2026-10-10T08:00:00.000'));

    const sinNada = o.participanteNuevo(perfil, { role: 'Joven' }, [], ahora);
    expect(sinNada.registradoEl).toBe(ahora);
    expect(sinNada.ultimaActividad).toBe(ahora);
  });

  test('cambio de centro: la nueva guarda la anterior y cancelar la restaura (P-J10, P-J17)', () => {
    const rutaA = 'proyectos/impulsa_centros/ambitos/a/participantes/lucia';
    const rutaB = 'proyectos/impulsa_centros/ambitos/b/participantes/lucia';
    const activa = {
      proyecto: 'impulsa_centros', ambitoId: 'a', ambitoNombre: 'IES Los Alcores', place: 'Andalucía',
      estado: 'activa', estadoEl: 1, estadoPor: 'marta', estadoPorNombre: 'Marta', vinculadaDesde: 1,
    };
    const pendiente = { estado: 'pendiente', estadoEl: 2, estadoPor: null, estadoPorNombre: null, vinculadaDesde: null };

    expect(o.participanteTrasCambio(pendiente, undefined, undefined, rutaA)).toBe(pendiente);

    const enB = o.participanteTrasCambio(pendiente, activa, rutaA, rutaB);
    expect(enB.estado).toBe('pendiente');
    expect(enB.anterior).toEqual({ ruta: rutaA, ...activa });

    const deVueltaEnA = o.participanteTrasCambio(pendiente, enB, rutaB, rutaA);
    expect(deVueltaEnA).toMatchObject({ estado: 'activa', estadoPor: 'marta', vinculadaDesde: 1 });
    expect(deVueltaEnA.anterior).toBeUndefined();

    // Ya aceptada en B, volver a A es una solicitud nueva.
    const aceptadaEnB = { ...enB, estado: 'activa' };
    expect(o.participanteTrasCambio(pendiente, aceptadaEnB, rutaB, rutaA).estado).toBe('pendiente');
    // Ir a un tercer centro tampoco restaura nada.
    expect(o.participanteTrasCambio(pendiente, enB, rutaB, 'otra').estado).toBe('pendiente');
  });
});

describe('compartirOportunidad', () => {
  const oferta = {
    source: 'infojobs',
    type: 'empleo',
    offerId: 'a1b2c3d4e5f60718293a4b5c6d7e8f',
    title: '  Auxiliar administrativo/a  ',
    entity: 'Gestoría Rivas',
    location: 'A Coruña',
    contextLabel: 'Guardado el 3 sep 2026',
    decisionChips: ['Experiencia requerida: Ninguna', '', 7, 'Estudios: ESO'],
    deadlineChip: 'Publicada el 30 sep',
    detailRows: [{ label: 'Requisitos', value: 'ESO' }, { label: 'Vacía', value: '' }, 'x'],
    links: [
      { label: 'Ver ficha completa en Infojobs', url: 'https://www.infojobs.net/x' },
      { label: 'Malo', url: 'javascript:alert(1)' },
    ],
    footer: 'Guardado desde el buscador de empleo',
    link: 'https://www.infojobs.net/x',
    externalUrl: 'ftp://empresa.es',
    // Lo del joven o de la persona orientadora no viaja.
    status: 'solicitada',
    statusAt: '2026-10-01',
    order: 3,
    isNew: false,
    savedAt: ts('2026-09-03T00:00:00Z'),
    originLabel: 'Compartida con alguien',
    sharedByName: 'Marta',
    remindBeforeDeadline: true,
    envio: 'proyectos/x/ambitos/y/envios/z',
    enviadaPor: 'otra',
  };

  describe('saneado de la oportunidad', () => {
    test('lista blanca de campos, textos recortados y solo enlaces http(s)', () => {
      expect(o.sanearOportunidad(oferta)).toEqual({
        source: 'infojobs',
        type: 'empleo',
        offerId: 'a1b2c3d4e5f60718293a4b5c6d7e8f',
        title: 'Auxiliar administrativo/a',
        entity: 'Gestoría Rivas',
        location: 'A Coruña',
        decisionChips: ['Experiencia requerida: Ninguna', 'Estudios: ESO'],
        deadlineChip: 'Publicada el 30 sep',
        detailRows: [{ label: 'Requisitos', value: 'ESO' }],
        links: [{ label: 'Ver ficha completa en Infojobs', url: 'https://www.infojobs.net/x' }],
        link: 'https://www.infojobs.net/x',
        remindBeforeDeadline: true, // «Avisar a los participantes 7 días antes» (OS05)
      });
      expect(o.sanearOportunidad({ ...oferta, remindBeforeDeadline: 'sí' })).not.toHaveProperty('remindBeforeDeadline');
    });

    test('largos máximos y número de elementos', () => {
      const larga = o.sanearOportunidad({
        title: 't'.repeat(1000),
        description: 'd'.repeat(20000),
        decisionChips: Array(30).fill('chip'),
        detailRows: Array(30).fill({ label: 'l', value: 'v'.repeat(9000) }),
        links: Array(30).fill({ label: 'l', url: 'https://a.es' }),
        link: `https://a.es/${'x'.repeat(3000)}`,
      });
      expect(larga.title).toHaveLength(300);
      expect(larga.description).toHaveLength(10000);
      expect(larga.decisionChips).toHaveLength(20);
      expect(larga.detailRows).toHaveLength(20);
      expect(larga.detailRows[0].value).toHaveLength(5000);
      expect(larga.links).toHaveLength(10);
      expect(larga.link).toBeUndefined(); // cortado no llevaría a ningún sitio
    });

    test('tipo desconocido: personalizada, como en la app', () => {
      expect(o.sanearOportunidad({ title: 'Beca', type: '<b>', customType: 'Beca' }))
        .toEqual({ title: 'Beca', type: 'personalizada', customType: 'Beca' });
    });

    test('sin título, o de InfoJobs sin id de oferta, no vale', () => {
      expect(o.sanearOportunidad({ ...oferta, title: '   ' })).toBeNull();
      expect(o.sanearOportunidad({ ...oferta, offerId: '../otro' })).toBeNull();
      expect(o.sanearOportunidad({ ...oferta, offerId: undefined })).toBeNull();
      expect(o.sanearOportunidad({ source: 'formacion', title: 'FP', offerId: 'a/b' })).toEqual({
        source: 'formacion', title: 'FP', type: 'personalizada',
      });
      expect(o.sanearOportunidad(null)).toBeNull();
      expect(o.sanearOportunidad('oferta')).toBeNull();
      expect(o.sanearOportunidad([oferta])).toBeNull();
    });
  });

  describe('entrada', () => {
    const valida = { oportunidad: oferta, destinatarios: ['lucia', 'pablo', 'lucia'] };

    test('destinatarios sin repetir, mensaje recortado y oportunidad saneada', () => {
      const e = o.leerEnvio({ ...valida, mensaje: `  ${'m'.repeat(1500)}  ` });
      expect(e.error).toBeUndefined();
      expect(e.destinatarios).toEqual(['lucia', 'pablo']);
      expect(e.grupo).toBeNull();
      expect(e.mensaje).toHaveLength(1000);
      expect(e.oportunidad).toEqual(o.sanearOportunidad(oferta));
      expect(o.leerEnvio(valida).mensaje).toBe('');
      expect(o.leerEnvio({ ...valida, mensaje: ' <b>Mira esta</b> ' }).mensaje).toBe('<b>Mira esta</b>'); // texto tal cual
    });

    test('entre 1 y 50 destinatarios con id válido', () => {
      expect(o.leerEnvio({ oportunidad: oferta, destinatarios: [] }).error).toMatch('entre 1 y 50');
      expect(o.leerEnvio({ oportunidad: oferta }).error).toMatch('entre 1 y 50');
      expect(o.leerEnvio({ oportunidad: oferta, destinatarios: Array.from({ length: 51 }, (_, i) => `u${i}`) }).error)
        .toMatch('entre 1 y 50');
      expect(o.leerEnvio({ oportunidad: oferta, destinatarios: ['users/otro'] }).error).toBeDefined();
      expect(o.leerEnvio({ oportunidad: oferta, destinatarios: [{ uid: 'x' }] }).error).toBeDefined();
      expect(o.leerEnvio(null).error).toBeDefined();
    });

    test('grupo, mensaje y oportunidad', () => {
      expect(o.leerEnvio({ ...valida, grupo: '../x' }).error).toBe('No encontramos ese envío.');
      expect(o.leerEnvio({ ...valida, grupo: 7 }).error).toBe('No encontramos ese envío.');
      expect(o.leerEnvio({ ...valida, mensaje: { html: 'x' } }).error).toBe('El mensaje no es válido.');
      expect(o.leerEnvio({ ...valida, oportunidad: { type: 'empleo' } }).error).toMatch('título');
      // «Compartir con más»: vale la oportunidad ya enviada.
      const mas = o.leerEnvio({ destinatarios: ['ana'], grupo: 'g1', mensaje: 'Hola' });
      expect(mas).toEqual({ destinatarios: ['ana'], grupo: 'g1', mensaje: 'Hola', oportunidad: null });
    });
  });

  test('un doc de envío por ámbito', () => {
    const c1 = { proyecto: 'impulsa_centros', ambitoId: 'c1' };
    const c2 = { proyecto: 'impulsa_centros', ambitoId: 'c2' };
    expect(o.agruparPorAmbito([
      { uid: 'a', ambito: c1 }, { uid: 'b', ambito: c2 }, { uid: 'c', ambito: { ...c1 } },
    ])).toEqual([
      { ambito: c1, destinatarios: [{ uid: 'a', ambito: c1 }, { uid: 'c', ambito: c1 }] },
      { ambito: c2, destinatarios: [{ uid: 'b', ambito: c2 }] },
    ]);
  });

  test('«Compartir con más»: el envío tiene que existir y ser de quien llama', () => {
    const mio = { enviadaPor: 'marta', oportunidad: { title: 'X' } };
    expect(o.envioDelGrupo([undefined, undefined], 'marta')).toEqual({ error: 'not-found' });
    expect(o.envioDelGrupo([mio, { enviadaPor: 'otra' }], 'marta')).toEqual({ error: 'permission-denied' });
    expect(o.envioDelGrupo([undefined, mio], 'marta')).toEqual({ base: mio });
  });

  test('a quien ya se la mandó el equipo no se le vuelve a mandar', () => {
    expect(o.yaRecibida({ envio: 'proyectos/p/ambitos/a/envios/g1', status: 'solicitada' })).toBe(true);
    // La guardó por su cuenta: se le marca como recibida.
    expect(o.yaRecibida({ title: 'Auxiliar', status: 'sin_solicitar' })).toBe(false);
    expect(o.yaRecibida({ envio: '' })).toBe(false);
    expect(o.yaRecibida(undefined)).toBe(false);
  });

  test('id de la copia: el de la oferta de InfoJobs o uno por envío', () => {
    expect(o.idCopia(o.sanearOportunidad(oferta), 'g1')).toBe('a1b2c3d4e5f60718293a4b5c6d7e8f');
    expect(o.idCopia({ source: 'formacion', title: 'FP' }, 'g1')).toBe('envio_g1');
    expect(o.idCopia({ source: 'manual', offerId: 'x', title: 'Beca' }, 'g1')).toBe('envio_g1');
  });

  test('la copia del joven: sin solicitar, nueva y con su origen', () => {
    const ahora = { servidor: true }; // FieldValue.serverTimestamp() en index.js
    const ruta = 'proyectos/impulsa_centros/ambitos/c1/envios/g1';
    const origen = o.origenCopia({ ruta, uid: 'marta', nombre: 'Marta Rivas', ahora, mensaje: 'Échale un ojo' });
    expect(origen).toEqual({
      originLabel: 'Recibida de Marta Rivas · orientador/a',
      isNew: true,
      envio: ruta,
      enviadaPorEquipo: true,
      enviadaPor: 'marta',
      enviadaPorNombre: 'Marta Rivas',
      enviadaEl: ahora,
      mensajeEquipo: 'Échale un ojo',
    });
    expect(o.origenCopia({ ruta, uid: 'marta', nombre: 'Marta', ahora, mensaje: '' })).not.toHaveProperty('mensajeEquipo');
    expect(o.origenCopia({ ruta, uid: 'marta', nombre: '', ahora }).originLabel).toBe('Recibida de tu equipo de orientación');

    const oportunidad = o.sanearOportunidad(oferta);
    const enviadaEl = new Date('2026-09-03T10:00:00Z');
    expect(o.copiaNueva(oportunidad, origen, 7, ahora, enviadaEl)).toEqual({
      ...oportunidad,
      ...origen,
      contextLabel: 'Guardado el 3 sep 2026', // no el «Guardado el …» de quien la envía
      footer: 'Recibida de Marta Rivas el 3 sep 2026',
      status: 'sin_solicitar',
      statusAt: '',
      savedAt: ahora,
      order: 7,
    });
    const sinNombre = o.origenCopia({ ruta, uid: 'marta', nombre: '', ahora });
    expect(o.copiaNueva(oportunidad, sinNombre, 0, ahora, enviadaEl).footer)
      .toBe('Recibida de tu equipo de orientación el 3 sep 2026');
  });

  test('la fecha de los textos es la de España, con el mes en tres letras', () => {
    expect(o.fechaCorta(new Date('2026-09-02T22:30:00Z'))).toBe('3 sep 2026'); // 00:30 en Madrid (verano)
    expect(o.fechaCorta(new Date('2026-12-31T23:30:00Z'))).toBe('1 ene 2027'); // 00:30 en Madrid (invierno)
    expect(o.fechaCorta(new Date('2026-05-10T12:00:00Z'))).toBe('10 may 2026');
  });

  test('el doc de envío y sus destinatarios', () => {
    const ahora = { servidor: true };
    const destinatarios = { lucia: o.destinatarioEnvio({ nombre: 'Lucía', apellidos: 'García', email: 'x' }, 'sin_solicitar', ahora) };
    expect(destinatarios.lucia).toEqual({ nombre: 'Lucía', apellidos: 'García', estado: 'sin_solicitar', estadoEl: ahora });
    expect(o.destinatarioEnvio(undefined, 'solicitada', ahora)).toEqual({ nombre: '', apellidos: '', estado: 'solicitada', estadoEl: ahora });

    const doc = o.envioNuevo({
      grupo: 'g1', uid: 'marta', nombre: 'Marta Rivas', enviadaEl: ahora, oportunidad: { title: 'X' }, mensaje: 'Hola', destinatarios,
    });
    expect(doc).toEqual({
      grupo: 'g1',
      enviadaPor: 'marta',
      enviadaPorNombre: 'Marta Rivas',
      enviadaEl: ahora,
      oportunidad: { title: 'X' },
      mensaje: 'Hola',
      destinatarios,
    });
    expect(o.envioNuevo({ grupo: 'g1', uid: 'm', nombre: 'M', enviadaEl: ahora, oportunidad: {}, mensaje: '', destinatarios }))
      .not.toHaveProperty('mensaje');
  });
});
