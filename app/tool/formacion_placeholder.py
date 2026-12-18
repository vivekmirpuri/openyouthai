"""Convierte los JSON de Joaquín al formato que le hemos pedido, para tener
formaciones de ejemplo en youthaidev mientras llega el catálogo bueno.

    python3 tool/formacion_placeholder.py CATALOGO.json SALIDAS.json
    python3 tool/formacion_a_firestore.py

Escribe tool/formacion/{titulos,centros,oferta_2026_27}.json (fuera de git).

ponytail: puente temporal. Los datos que Joaquín todavía no manda (duración,
prácticas, módulos, requisitos, turno, plazo, enlaces) se rellenan con valores
de ejemplo (RELLENO) para ver la tarjeta completa. No son datos reales de cada
título. Cuando llegue el catálogo en el formato pedido, se copia a esa carpeta
y este script sobra.
"""
import json
import sys
from pathlib import Path

TIPOS = {1: 'ciclo_grado_basico', 2: 'ciclo_grado_medio', 3: 'ciclo_grado_superior'}
MODALIDADES = {'Presencial': 'presencial', 'Semipresencial': 'semipresencial', 'Virtual': 'a_distancia'}
TITULARIDAD = {'Público': 'publica', 'Privado': 'privada', 'Concertado': 'concertada'}

# Valores de ejemplo por tipo, solo para localhost (ver docstring).
_COMUNES = ['Itinerario personal para la empleabilidad', 'Digitalización aplicada a los sectores productivos',
            'Sostenibilidad aplicada al sistema productivo', 'Proyecto intermodular']
RELLENO = {
    'ciclo_grado_basico': dict(
        duracion_horas=2000, duracion_cursos=2, horas_formacion_empresa=240,
        requisitos_acceso=['Tener entre 15 y 17 años', 'Propuesta del equipo docente'],
        modulos=['Ámbito de Comunicación y Ciencias Sociales', 'Ámbito de Ciencias Aplicadas', 'Proyecto intermodular']),
    'ciclo_grado_medio': dict(
        duracion_horas=2000, duracion_cursos=2, horas_formacion_empresa=500,
        requisitos_acceso=['Título de ESO', 'Título de Técnico Básico', 'Prueba de acceso a grado medio'],
        modulos=_COMUNES),
    'ciclo_grado_superior': dict(
        duracion_horas=2000, duracion_cursos=2, horas_formacion_empresa=500,
        requisitos_acceso=['Título de Bachillerato', 'Título de Técnico', 'Prueba de acceso a grado superior'],
        modulos=_COMUNES),
    'curso_especializacion': dict(
        duracion_horas=600, duracion_cursos=1, horas_formacion_empresa=None,
        requisitos_acceso=['Título de Técnico o Técnico Superior del ciclo relacionado'],
        modulos=[]),
}


def web(valor):
    """Las webs llegan sin https:// ("www.iesabdera.com")."""
    if not valor:
        return None
    return valor if valor.startswith('http') else f'https://{valor}'


def main(catalogo, salidas, destino):
    cat = json.load(open(catalogo, encoding='utf-8'))
    sal = json.load(open(salidas, encoding='utf-8'))['ofertas']
    ofertas = [o for o in cat['ofertas'] if o['grado_sistema_fp'] in ('D', 'E') and o['codigo_catalogo_todofp']]

    def tipo(o):
        return 'curso_especializacion' if o['grado_sistema_fp'] == 'E' else TIPOS.get(o['nivel'])

    titulos = [{
        'id': o['codigo_catalogo_todofp'],
        'tipo': tipo(o),
        'grado_sistema_fp': o['grado_sistema_fp'],
        'nombre': o['denominacion'],
        'nombre_completo': None,
        'familia_profesional': (o['familias_profesionales'] or [None])[0],
        **RELLENO.get(tipo(o), {}),
        'salidas_profesionales': (sal.get(o['codigo_catalogo_todofp']) or {}).get('salidas_profesionales') or [],
        'url_ficha_todofp': 'https://www.todofp.es',
        'norma': None,
    } for o in ofertas]

    usados = {c['centro_id'] for o in ofertas for c in o['centros_autorizados']}
    centros = [{
        'id': c['centro_id'],
        'codigo_centro': c['codigo_centro'],
        'nombre': c['nombre'],
        'titularidad': TITULARIDAD.get(c['titularidad']),
        'direccion': c['direccion'],
        'codigo_postal': c['codigo_postal'],
        'localidad': c['localidad'],
        'municipio': c['municipio'],
        'provincia': c['provincia'],
        'comunidad_autonoma': c['comunidad_autonoma'],
        'web': web(c['web']),
        'telefono': c['telefono'],
        'email': (c['email'] or '').lower() or None,
    } for i, c in cat['centros'].items() if i in usados]

    oferta = [{
        'titulo_id': o['codigo_catalogo_todofp'],
        'centro_id': c['centro_id'],
        'modalidad': MODALIDADES.get(m, m.lower()),
        'turno': None if m == 'Virtual' else ('mañana', 'tarde')[sum(map(ord, c['centro_id'])) % 2],
        'fin_inscripcion': '2026-07-15',
        'url': None,
    } for o in ofertas for c in o['centros_autorizados'] for m in (c['modalidades'] or ['Presencial'])]

    destino.mkdir(parents=True, exist_ok=True)
    version = cat['metadata']['fecha_generacion'][:10]
    for nombre, datos in [
        ('titulos', {'version': version, 'titulos': titulos}),
        ('centros', {'version': version, 'centros': centros}),
        ('oferta_2026_27', {'curso_academico': '2026/27', 'oferta': oferta}),
    ]:
        ruta = destino / f'{nombre}.json'
        ruta.write_text(json.dumps(datos, ensure_ascii=False), encoding='utf-8')
        print(f'{ruta}: {len(next(v for v in datos.values() if isinstance(v, list)))} entradas')


if __name__ == '__main__':
    raiz = Path(__file__).resolve().parent.parent
    main(sys.argv[1], sys.argv[2], raiz / 'tool' / 'formacion')
