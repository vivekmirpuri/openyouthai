const s = require('./shareOpportunity');

describe('correo de la persona orientadora (08d)', () => {
  test('pide arroba y dominio con punto', () => {
    expect(s.isValidEmail('marta.rivas@edu.xunta.gal')).toBe(true);
    expect(s.isValidEmail('  marta@centro.es ')).toBe(true);
    expect(s.isValidEmail('marta.rivasedu.xunta.gal')).toBe(false);
    expect(s.isValidEmail('marta@centro')).toBe(false);
    expect(s.isValidEmail('')).toBe(false);
    expect(s.isValidEmail(undefined)).toBe(false);
  });

  test('busca el correo tal cual y en minúsculas', () => {
    expect(s.emailCandidates(' Marta@Centro.es ')).toEqual(['Marta@Centro.es', 'marta@centro.es']);
    expect(s.emailCandidates('marta@centro.es')).toEqual(['marta@centro.es']);
  });
});

describe('a quién se le puede compartir', () => {
  test('solo a una persona orientadora de alta', () => {
    const joven = { role: 'Alumno', email: 'a@b.es' };
    const baja = { role: 'Orientador', email: 'b@b.es', removed: true };
    const orientadora = { role: 'Orientador', email: 'c@b.es', name: 'Marta' };
    expect(s.pickOrientator([joven])).toBeNull();
    expect(s.pickOrientator([baja])).toBeNull();
    expect(s.pickOrientator([joven, baja, orientadora])).toBe(orientadora);
  });

  test('cualquier correo: si es de una orientadora, su correo de alta y su nombre', () => {
    const orientadora = { role: 'Orientador', email: 'marta@edu.xunta.gal', name: 'Marta', surnames: 'Rivas' };
    expect(s.recipientFor(orientadora, 'MARTA@edu.xunta.gal')).toEqual({ to: 'marta@edu.xunta.gal', name: 'Marta Rivas' });
    expect(s.recipientFor(null, ' amiga@correo.es ')).toEqual({ to: 'amiga@correo.es', name: '' });
  });

  test('ids de oportunidad: InfoJobs, Firestore y formaciones con "@"; nunca "/"', () => {
    expect(s.isValidOpportunityId('a1b2c3')).toBe(true);
    expect(s.isValidOpportunityId('12242003@M150000000G@a_distancia')).toBe(true);
    expect(s.isValidOpportunityId('users/otro/opportunities/x')).toBe(false);
    expect(s.isValidOpportunityId('')).toBe(false);
  });

  test('tope diario de correos por persona', () => {
    expect(s.nextShareCount(undefined, '2026-09-29')).toEqual({ day: '2026-09-29', count: 1 });
    expect(s.nextShareCount({ day: '2026-09-29', count: 5 }, '2026-09-29')).toEqual({ day: '2026-09-29', count: 6 });
    expect(s.nextShareCount({ day: '2026-09-29', count: s.MAX_SHARES_PER_DAY }, '2026-09-29')).toBeNull();
    expect(s.nextShareCount({ day: '2026-09-28', count: s.MAX_SHARES_PER_DAY }, '2026-09-29'))
      .toEqual({ day: '2026-09-29', count: 1 });
  });

  test('el tope también cuenta varios de golpe (envíos del equipo)', () => {
    expect(s.nextShareCount({ day: 'd', count: 150 }, 'd', 50, 200)).toEqual({ day: 'd', count: 200 });
    expect(s.nextShareCount({ day: 'd', count: 151 }, 'd', 50, 200)).toBeNull();
    expect(s.nextShareCount(undefined, 'd', 201, 200)).toBeNull();
  });

  test('nombre completo sin huecos sobrantes', () => {
    expect(s.fullName({ name: 'Marta', surnames: 'Rivas' })).toBe('Marta Rivas');
    expect(s.fullName({ name: 'Marta' })).toBe('Marta');
    expect(s.fullName(undefined)).toBe('');
  });
});

describe('el correo que se envía', () => {
  const oportunidad = {
    type: 'formacion',
    title: 'Grado Superior en Desarrollo de Aplicaciones Web',
    entity: 'IES Zalaeta',
    location: 'A Coruña',
    decisionChips: ['FP · Grado D'],
    link: 'https://formacion.xunta.gal/daw',
  };

  test('lleva la oportunidad y el mensaje', () => {
    const html = s.buildShareEmailHtml({
      orientatorName: 'Marta Rivas',
      studentName: 'Lucía Pérez',
      opportunity: oportunidad,
      message: 'Me interesa este ciclo. ¿Lo vemos el jueves?',
    });
    expect(html).toContain('Hola Marta Rivas');
    expect(html).toContain('Lucía Pérez ha compartido una oportunidad contigo');
    expect(html).toContain('Grado Superior en Desarrollo de Aplicaciones Web');
    expect(html).toContain('IES Zalaeta · A Coruña');
    expect(html).toContain('FP · Grado D');
    expect(html).toContain('https://formacion.xunta.gal/daw');
    expect(html).toContain('¿Lo vemos el jueves?');
  });

  test('sin nombre (no es orientadora de YoüthAI) saluda sin hueco', () => {
    const html = s.buildShareEmailHtml({ orientatorName: '', studentName: 'Lucía', opportunity: oportunidad });
    expect(html).toContain('Hola 👋🏾');
    expect(html).not.toContain('Hola  ');
  });

  test('sin mensaje no pinta el bloque del mensaje', () => {
    const html = s.buildShareEmailHtml({ orientatorName: 'M', studentName: 'L', opportunity: oportunidad, message: '  ' });
    expect(html).not.toContain('Su mensaje');
  });

  test('escapa lo que escribe la persona joven', () => {
    const html = s.buildShareEmailHtml({
      orientatorName: 'M',
      studentName: '<b>L</b>',
      opportunity: { ...oportunidad, title: '<script>x</script>' },
      message: '<img src=x onerror=alert(1)>',
    });
    expect(html).not.toContain('<script>x</script>');
    expect(html).not.toContain('<img src=x');
    expect(html).toContain('&lt;script&gt;');
  });

  test('no mete enlaces que no sean http(s)', () => {
    const html = s.buildShareEmailHtml({
      orientatorName: 'M',
      studentName: 'L',
      opportunity: { ...oportunidad, link: 'javascript:alert(1)' },
    });
    expect(html).not.toContain('javascript:');
    expect(html).not.toContain('Ver la oportunidad');
  });

  test('los chips de una oferta guardada antes también dicen su categoría', () => {
    const html = s.buildShareEmailHtml({
      orientatorName: 'M',
      studentName: 'L',
      opportunity: {
        type: 'empleo',
        title: 'Auxiliar',
        decisionChips: ['Al menos 3 años', 'Estudios: ESO'],
        deadlineChip: 'Publicada el 30 sep',
      },
    });
    expect(html).toContain('Experiencia requerida: ≥ 3 años');
    expect(html).toContain('Estudios: ESO');
    expect(html).toContain('Publicada el 30 sep');

    // Las formaciones no son de InfoJobs: sus chips van tal cual.
    const formacion = s.buildShareEmailHtml({ orientatorName: 'M', studentName: 'L', opportunity: oportunidad });
    expect(formacion).not.toContain('Experiencia requerida');
  });

  test('experiencia requerida: lo que manda InfoJobs, con su categoría', () => {
    expect(s.experienciaRequerida('Al menos 1 año')).toBe('Experiencia requerida: ≥ 1 año');
    expect(s.experienciaRequerida('Más de 5 años')).toBe('Experiencia requerida: > 5 años');
    expect(s.experienciaRequerida('No Requerida')).toBe('Experiencia requerida: Ninguna');
    expect(s.experienciaRequerida('Otra cosa')).toBe('Experiencia requerida: Otra cosa');
  });

  test('el mensaje se corta al máximo', () => {
    expect(s.cleanMessage('x'.repeat(5000))).toHaveLength(s.MAX_MESSAGE);
  });
});

describe('correo a la persona joven cuando el equipo le envía una oportunidad (OS06–OS08)', () => {
  const oportunidad = { type: 'formacion', title: 'Curso de <b>cocina</b>', entity: 'Cruz Roja', location: 'Vigo' };

  test('saluda a la joven, nombra al equipo y enlaza a sus Recibidas', () => {
    const html = s.buildTeamShareEmailHtml({
      studentName: 'Lucía',
      orientatorName: 'Marta Rivas',
      opportunity: oportunidad,
      message: 'Creo que te encaja.',
      appUrl: 'https://youthai.app',
    });
    expect(s.teamShareSubject('Marta Rivas')).toBe('Marta Rivas te ha enviado una oportunidad');
    expect(html).toContain('Hola Lucía');
    expect(html).toContain('Marta Rivas te ha enviado una oportunidad');
    expect(html).toContain('Curso de &lt;b&gt;cocina&lt;/b&gt;');
    expect(html).toContain('Creo que te encaja.');
    expect(html).toContain('href="https://youthai.app/oportunidades?recibidas=1"');
  });

  test('sin nombre del equipo ni appUrl no deja huecos ni botón', () => {
    const html = s.buildTeamShareEmailHtml({ studentName: '', orientatorName: '', opportunity: oportunidad });
    expect(html).toContain('Tu equipo de orientación te ha enviado una oportunidad');
    expect(html).not.toContain('Verla en YoüthAI');
  });

  test('el correo de compartir de la joven no cambia', () => {
    const html = s.buildShareEmailHtml({ orientatorName: 'M', studentName: 'Lucía', opportunity: oportunidad });
    expect(html).toContain('Lucía ha compartido una oportunidad contigo');
    expect(html).not.toContain('Verla en YoüthAI');
  });
});
