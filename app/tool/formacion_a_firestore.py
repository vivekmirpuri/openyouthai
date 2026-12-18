"""Sube el catálogo de formación a Firestore de youthaidev con la estructura
pedida a Joaquín, un documento por elemento de cada lista:

    titulos.json         -> formacion_titulos/{id}
    centros.json         -> formacion_centros/{id}
    oferta_2026_27.json  -> formacion_oferta/{titulo_id}@{centro_id}@{modalidad}
                            (+ curso_academico, que en el fichero va arriba)

    python3 tool/formacion_a_firestore.py [CARPETA]

CARPETA tiene esos tres ficheros; por defecto tool/formacion (la genera
formacion_placeholder.py). Usa la sesión de gcloud de CUENTA; si pide
reautenticar: gcloud auth login CUENTA. Con el Python de python.org en Mac, si
falla el certificado SSL: SSL_CERT_FILE=$(python3 -m certifi) delante.

ponytail: de momento sube una muestra fija de MUESTRA ofertas y solo los
títulos y centros que usan; None para subirlo todo. No borra lo que ya haya:
si cambian los ids, vaciar antes las tres colecciones.
"""
import json
import os
import random
import subprocess
import sys
import urllib.request
from pathlib import Path

PROYECTO = os.environ['FIREBASE_PROJECT']
CUENTA = os.environ['GCLOUD_ACCOUNT']
MUESTRA = 200


def valor(v):
    """JSON normal al formato con tipos de la API REST de Firestore."""
    if v is None:
        return {'nullValue': None}
    if isinstance(v, bool):
        return {'booleanValue': v}
    if isinstance(v, int):
        return {'integerValue': str(v)}
    if isinstance(v, float):
        return {'doubleValue': v}
    if isinstance(v, str):
        return {'stringValue': v}
    if isinstance(v, list):
        return {'arrayValue': {'values': [valor(x) for x in v]}}
    return {'mapValue': {'fields': {k: valor(x) for k, x in v.items()}}}


def documentos(carpeta):
    """[(ruta, datos)] de las tres colecciones."""
    def leer(nombre):
        return json.loads((carpeta / f'{nombre}.json').read_text(encoding='utf-8'))

    fichero = leer('oferta_2026_27')
    oferta = fichero['oferta']
    if MUESTRA and len(oferta) > MUESTRA:
        oferta = random.Random(2026).sample(oferta, MUESTRA)
    titulos = {o['titulo_id'] for o in oferta}
    centros = {o['centro_id'] for o in oferta}
    return [
        *[(f'formacion_titulos/{t["id"]}', t) for t in leer('titulos')['titulos'] if t['id'] in titulos],
        *[(f'formacion_centros/{c["id"]}', c) for c in leer('centros')['centros'] if c['id'] in centros],
        *[(f'formacion_oferta/{o["titulo_id"]}@{o["centro_id"]}@{o["modalidad"]}',
           {**o, 'curso_academico': fichero['curso_academico']}) for o in oferta],
    ]


def main(carpeta):
    docs = documentos(carpeta)
    for coleccion in ('formacion_titulos', 'formacion_centros', 'formacion_oferta'):
        print(f'{coleccion}: {sum(r.startswith(coleccion + "/") for r, _ in docs)}')
    subir(docs)


def subir(docs, proyecto=PROYECTO):
    """Escribe [(ruta, datos)] en Firestore (crea o reemplaza cada documento)."""
    raiz = f'projects/{proyecto}/databases/(default)/documents'
    token = subprocess.run(['gcloud', 'auth', 'print-access-token', '--account', CUENTA],
                           capture_output=True, text=True, check=True).stdout.strip()
    for i in range(0, len(docs), 500):  # máximo de la API por petición
        cuerpo = {'writes': [{'update': {'name': f'{raiz}/{ruta}', 'fields': {k: valor(v) for k, v in datos.items()}}}
                             for ruta, datos in docs[i:i + 500]]}
        peticion = urllib.request.Request(
            f'https://firestore.googleapis.com/v1/{raiz}:batchWrite',
            data=json.dumps(cuerpo).encode(), method='POST',
            headers={'Authorization': f'Bearer {token}', 'Content-Type': 'application/json'})
        respuesta = json.loads(urllib.request.urlopen(peticion).read())
        fallos = [s for s in respuesta.get('status', []) if s.get('code')]
        if fallos:
            sys.exit(f'Fallaron {len(fallos)} escrituras: {fallos[0]}')
    print(f'{len(docs)} documentos subidos a {proyecto}')


if __name__ == '__main__':
    raiz = Path(__file__).resolve().parent.parent
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else raiz / 'tool' / 'formacion')
