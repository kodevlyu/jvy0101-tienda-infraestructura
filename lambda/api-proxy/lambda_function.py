import os
import json
import base64
import logging
import urllib.request
import urllib.error
from urllib.parse import unquote

logger = logging.getLogger()
logger.setLevel(logging.INFO)

RUTAS = {
    "/api/productos": 8083,
    "/api/categorias": 8083,
    "/api/pagos": 8084,
    "/api/pedidos": 8085,
    "/api/usuarios": 8086,
    "/api/direcciones": 8086
}

METODOS = {"GET", "POST", "PUT", "DELETE"}


class SinRedireccion(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


cliente = urllib.request.build_opener(
    urllib.request.ProxyHandler({}),
    SinRedireccion()
)


def respuesta(codigo, contenido):
    return {
        "statusCode": codigo,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(contenido)
    }


def obtener_puerto(ruta):
    for prefijo, puerto in RUTAS.items():
        if ruta == prefijo or ruta.startswith(prefijo + "/"):
            return puerto
    return None


def lambda_handler(event, context):
    ruta = event.get("rawPath", "")
    metodo = event.get("requestContext", {}).get(
        "http", {}
    ).get("method", "")

    ruta_decodificada = unquote(ruta)

    if (
        ".." in ruta_decodificada
        or "\\" in ruta_decodificada
        or "%" in ruta_decodificada
        or "?" in ruta_decodificada
        or "#" in ruta_decodificada
        or any(ord(c) < 32 for c in ruta_decodificada)
    ):
        return respuesta(400, {"error": "Ruta invalida"})

    if metodo not in METODOS:
        return respuesta(405, {"error": "Metodo no permitido"})

    puerto = obtener_puerto(ruta)

    if puerto is None:
        return respuesta(404, {"error": "Ruta no encontrada"})

    host = os.environ.get("BACKEND_HOST")

    if not host:
        return respuesta(500, {"error": "Backend no configurado"})

    url = f"http://{host}:{puerto}{ruta}"

    consulta = event.get("rawQueryString", "")

    if consulta:
        url += "?" + consulta

    cuerpo = event.get("body")
    datos = None

    if cuerpo is not None:
        try:
            if event.get("isBase64Encoded"):
                datos = base64.b64decode(cuerpo, validate=True)
            else:
                datos = cuerpo.encode("utf-8")
        except (ValueError, TypeError):
            return respuesta(400, {"error": "Cuerpo invalido"})

    headers = {
        k.lower(): v
        for k, v in (event.get("headers") or {}).items()
    }

    solicitud = urllib.request.Request(
        url,
        data=datos,
        method=metodo,
        headers={
            "Content-Type": headers.get(
                "content-type", "application/json"
            ),
            "Accept": "application/json"
        }
    )

    try:
        with cliente.open(solicitud, timeout=8) as resultado:
            logger.info(
                "PROXY_OK metodo=%s ruta=%s estado=%s",
                metodo, ruta, resultado.status
            )

            return {
                "statusCode": resultado.status,
                "headers": {
                    "Content-Type": resultado.headers.get(
                        "Content-Type", "application/json"
                    )
                },
                "body": resultado.read().decode("utf-8")
            }

    except urllib.error.HTTPError as error:
        if 300 <= error.code < 400:
            return respuesta(502, {"error": "Redireccion no permitida"})

        return {
            "statusCode": error.code,
            "headers": {
                "Content-Type": error.headers.get(
                    "Content-Type", "application/json"
                )
            },
            "body": error.read().decode("utf-8")
        }

    except (urllib.error.URLError, TimeoutError):
        logger.exception("Error de conexion con backend")
        return respuesta(502, {"error": "Backend no disponible"})
