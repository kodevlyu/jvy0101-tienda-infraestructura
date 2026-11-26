import json
import logging
from decimal import Decimal
from datetime import datetime, timezone
from uuid import UUID

logger = logging.getLogger()
logger.setLevel(logging.INFO)


def procesar_pedido(evento):
    campos = [
        "eventId",
        "tipo",
        "pedidoId",
        "total",
        "estado",
        "origen",
        "fecha"
    ]

    for campo in campos:
        if campo not in evento:
            raise ValueError(f"Campo requerido: {campo}")

    UUID(evento["eventId"])

    if evento["tipo"] != "PEDIDO_CREADO":
        raise ValueError("Tipo de evento no soportado")

    if evento["origen"] != "ms-pedidos":
        raise ValueError("Origen no autorizado para este flujo")

    if type(evento["pedidoId"]) is not int or evento["pedidoId"] <= 0:
        raise ValueError("Identificador de pedido invalido")

    total = Decimal(str(evento["total"]))

    if not total.is_finite() or total <= 0:
        raise ValueError("Total invalido")

    resultado = {
        "eventId": evento["eventId"],
        "pedidoId": evento["pedidoId"],
        "total": str(total),
        "estadoPedido": evento["estado"],
        "resultado": "PROCESADO",
        "fechaProcesamiento": datetime.now(
            timezone.utc
        ).isoformat()
    }

    logger.info(
        "PEDIDO_PROCESADO %s",
        json.dumps(resultado)
    )

    return resultado


def lambda_handler(event, context):
    fallidos = []

    for registro in event["Records"]:
        try:
            evento = json.loads(registro["body"])
            procesar_pedido(evento)

        except Exception:
            logger.exception(
                "Error procesando mensaje %s",
                registro["messageId"]
            )

            fallidos.append({
                "itemIdentifier": registro["messageId"]
            })

    return {
        "batchItemFailures": fallidos
    }