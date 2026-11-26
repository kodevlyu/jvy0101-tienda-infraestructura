import sys
import json

from test_gateway import solicitar


def main():

    base_url = sys.argv[1]

    print("PRUEBA END-TO-END JVY0101")
    print("=" * 50)

    datos = {
        "total": 24990,
        "estado": "PENDIENTE"
    }

    codigo, contenido = solicitar(
        base_url,
        "/api/pedidos",
        "POST",
        datos
    )

    print(f"Creacion de pedido: HTTP {codigo}")

    if codigo not in (200, 201):
        raise RuntimeError(contenido)

    pedido = json.loads(contenido)
    pedido_id = pedido["id"]

    print(json.dumps(pedido, indent=2))
    print(f"PEDIDO_ID={pedido_id}")

    codigo, contenido = solicitar(
        base_url,
        f"/api/pagos/pedido/{pedido_id}"
    )

    print(f"Consulta de pago: HTTP {codigo}")

    if codigo != 200:
        raise RuntimeError(contenido)

    pagos = json.loads(contenido)
    assert isinstance(pagos, list) and len(pagos) == 1
    pago = pagos[0]

    print(json.dumps(pago, indent=2))

    assert pago["pedidoId"] == pedido_id
    assert float(pago["monto"]) == float(datos["total"])
    assert pedido["estado"] == "PENDIENTE"

    print("=" * 50)
    print("PEDIDO Y PAGO VERIFICADOS CORRECTAMENTE")
    print("Pendiente verificar procesamiento SQS y Lambda")


if __name__ == "__main__":
    main()
