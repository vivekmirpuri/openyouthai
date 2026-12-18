"""Centros y territorios del alta (LOGIN v2) desde el Excel de Ayuda en Acción:

    hoja impulsa_centros       CENTRO EDUCATIVO, DIRECCIÓN, Municipio, Provincia, Comunidad autónoma
    hoja impulsa_empleo_joven  Comunidad autónoma, Municipio, Dirección oficina

    centros/{id}     {nombre, municipioId, municipio, provincia, ccaa}
    municipios/{id}  {nombre, provincia, ccaa, proyectos}
    proyectos/{impulsa_centros|impulsa_empleo_joven}  {comunidades} (lo muestra el panel)

    python3 tool/registro_a_firestore.py EXCEL [PROYECTO]

PROYECTO: youthaidev por defecto; necesita openpyxl. Crea o actualiza (ids sacados de los nombres:
volver a ejecutarlo no duplica) y no borra nada. Mismas credenciales que
formacion_a_firestore.py. Imprime lo que sube y las filas que deja fuera.
"""
import re
import sys
import unicodedata
from pathlib import Path

import openpyxl

from formacion_a_firestore import PROYECTO, subir

# La lista de la app (lib/data/ccas.dart): la app busca centros y municipios por
# ese valor exacto.
CCAAS = re.findall(r'"([^"]+)"', (Path(__file__).resolve().parent.parent /
                                 'lib' / 'data' / 'ccas.dart').read_text())
ALIAS = {'asturias': 'Principado de Asturias', 'madrid': 'Comunidad de Madrid',
         'c. valenciana': 'Comunidad Valenciana', 'murcia': 'Región de Murcia',
         'baleares': 'Islas Baleares'}
# Erratas y abreviaturas del Excel.
CORRECCIONES = {'Las Palmas de Gran Canara': 'Las Palmas de Gran Canaria',
                'Chiclana de la Fra': 'Chiclana de la Frontera'}
# Provincia por los dos primeros dígitos del código postal (códigos INE).
PROVINCIAS = [
    'Álava', 'Albacete', 'Alicante', 'Almería', 'Ávila', 'Badajoz', 'Islas Baleares',
    'Barcelona', 'Burgos', 'Cáceres', 'Cádiz', 'Castellón', 'Ciudad Real', 'Córdoba',
    'A Coruña', 'Cuenca', 'Girona', 'Granada', 'Guadalajara', 'Gipuzkoa', 'Huelva',
    'Huesca', 'Jaén', 'León', 'Lleida', 'La Rioja', 'Lugo', 'Madrid', 'Málaga', 'Murcia',
    'Navarra', 'Ourense', 'Asturias', 'Palencia', 'Las Palmas', 'Pontevedra',
    'Salamanca', 'Santa Cruz de Tenerife', 'Cantabria', 'Segovia', 'Sevilla', 'Soria',
    'Tarragona', 'Teruel', 'Toledo', 'Valencia', 'Valladolid', 'Bizkaia', 'Zamora',
    'Zaragoza', 'Ceuta', 'Melilla']
EMPLEO_JOVEN = 'impulsa_empleo_joven'


def sin_tildes(texto):
    return unicodedata.normalize('NFKD', texto).encode('ascii', 'ignore').decode()


def slug(texto):
    return '-'.join(sin_tildes(texto).lower().replace('-', ' ').replace('/', ' ').split())


def limpio(celda):
    return ' '.join(re.sub(r'\s*/\s*', ' / ', str(celda or '')).split())


def comunidad(texto):
    clave = sin_tildes(limpio(texto)).lower()
    for ccaa in CCAAS:
        if sin_tildes(ccaa).lower() == clave:
            return ccaa
    if clave in ALIAS:
        return ALIAS[clave]
    sys.exit(f'Comunidad autónoma desconocida en el Excel: «{texto}»')


def provincia_por_cp(direccion):
    cp = re.search(r'\b(\d{5})\b', direccion or '')
    if not cp or not 1 <= int(cp[1][:2]) <= 52:
        return None
    return PROVINCIAS[int(cp[1][:2]) - 1]


def filas(hoja):
    return [fila for fila in list(hoja.iter_rows(values_only=True))[1:] if any(fila)]


def documentos(excel):
    libro = openpyxl.load_workbook(excel, read_only=True, data_only=True)
    municipios, centros, fuera = {}, {}, []

    def municipio(nombre, provincia, ccaa):
        nombre = CORRECCIONES.get(nombre, nombre)
        ident = slug(f'{nombre} {provincia}')
        municipios.setdefault(ident, {'nombre': nombre, 'provincia': provincia,
                                      'ccaa': ccaa, 'proyectos': []})
        return ident

    for nombre, _, muni, provincia, ccaa in filas(libro['impulsa_centros']):
        nombre, muni, provincia = limpio(nombre), limpio(muni), limpio(provincia)
        if not (nombre and muni and provincia):
            fuera.append(f'centro «{nombre}»: falta el municipio o la provincia')
            continue
        ident = municipio(muni, provincia, comunidad(ccaa))
        m = municipios[ident]
        centros[slug(f'{nombre} {m["nombre"]}')] = {
            'nombre': nombre, 'municipioId': ident, 'municipio': m['nombre'],
            'provincia': provincia, 'ccaa': m['ccaa']}

    for ccaa, muni, direccion in filas(libro['impulsa_empleo_joven']):
        provincia = provincia_por_cp(str(direccion or ''))
        if not (limpio(muni) and provincia):
            fuera.append(f'Empleo Joven «{limpio(muni)}»: falta el municipio o el código postal')
            continue
        m = municipios[municipio(limpio(muni), provincia, comunidad(ccaa))]
        m['proyectos'] = [EMPLEO_JOVEN]

    comunidades = lambda docs: sorted({d['ccaa'] for d in docs}, key=sin_tildes)
    docs = [
        ('proyectos/impulsa_centros', {'comunidades': comunidades(centros.values())}),
        (f'proyectos/{EMPLEO_JOVEN}', {'comunidades': comunidades(
            m for m in municipios.values() if m['proyectos'])}),
        *[(f'municipios/{i}', m) for i, m in municipios.items()],
        *[(f'centros/{i}', c) for i, c in centros.items()],
    ]
    return docs, fuera


def resumen(docs, fuera):
    for ruta, datos in docs:
        print(ruta, datos)
    for motivo in fuera:
        print('FUERA:', motivo)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    # Autocomprobación de la limpieza con casos del Excel.
    assert comunidad('EXTREMADURA') == 'Extremadura'
    assert comunidad('C. Valenciana') == 'Comunidad Valenciana'
    assert provincia_por_cp('Plaza Santo Domingo 6, entreplanta A. 06800. Mérida') == 'Badajoz'
    assert limpio(' La Felguera /Langreo ') == 'La Felguera / Langreo'
    docs, fuera = documentos(sys.argv[1])
    resumen(docs, fuera)
    subir(docs, sys.argv[2] if len(sys.argv) > 2 else PROYECTO)
