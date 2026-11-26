import sys
import json
import boto3
import urllib.request
import urllib.error

from botocore.auth import SigV4Auth
from botocore.awsrequest import AWSRequest

REGION = "us-east-1"

session = boto3.Session(region_name=REGION)


def solicitar(base_url, ruta, metodo="GET", datos=None):

    credenciales = session.get_credentials()

    if credenciales is None:
        raise RuntimeError("Credenciales AWS no disponibles")

    url = base_url.rstrip("/") + ruta

    cuerpo = None

    if datos is not None:
        cuerpo = json.dumps(datos).encode("utf-8")

    solicitud = AWSRequest(
        method=metodo,
        url=url,
        data=cuerpo,
        headers={"Content-Type": "application/json"}
    )

    SigV4Auth(
        credenciales.get_frozen_credentials(),
        "execute-api",
        REGION
    ).add_auth(solicitud)

    peticion = urllib.request.Request(
        url,
        data=cuerpo,
        headers=dict(solicitud.headers.items()),
        method=metodo
    )

    try:
        with urllib.request.urlopen(
            peticion, timeout=25
        ) as respuesta:

            contenido = respuesta.read().decode("utf-8")

            return respuesta.status, contenido

    except urllib.error.HTTPError as error:
        return error.code, error.read().decode("utf-8")


def main():

    base_url = sys.argv[1]

    rutas = [
        "/api/productos",
        "/api/categorias",
        "/api/pagos",
        "/api/pedidos",
        "/api/usuarios",
        "/api/direcciones"
    ]

    fallidos = 0

    print("PRUEBAS AUTENTICADAS API GATEWAY")
    print("-" * 50)

    for ruta in rutas:

        codigo, contenido = solicitar(base_url, ruta)

        resultado = "OK" if codigo == 200 else "ERROR"

        print(f"{codigo} | {ruta} | {resultado}")

        if codigo != 200:
            print(contenido)
            fallidos += 1

    print("-" * 50)
    print(f"Exitosas: {len(rutas) - fallidos}/{len(rutas)}")
    print(f"Fallidas: {fallidos}")

    sys.exit(1 if fallidos else 0)


if __name__ == "__main__":
    main()
