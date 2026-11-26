import sys
import json
from test_gateway import solicitar

url = sys.argv[1]
pedido_id = int(sys.argv[2])

codigo, contenido = solicitar(
    url, f"/api/pedidos/{pedido_id}"
)

assert codigo == 200, contenido

pedido = json.loads(contenido)

codigo, contenido = solicitar(
    url, f"/api/pagos/pedido/{pedido_id}"
)

assert codigo == 200, contenido

pagos = json.loads(contenido)

assert isinstance(pagos, list)
assert len(pagos) == 1

pago = pagos[0]

assert pedido["id"] == pedido_id
assert pago["pedidoId"] == pedido_id
assert float(pago["monto"]) == float(pedido["total"])
assert pedido["estado"] == "PENDIENTE"

print("PEDIDO Y PAGO VERIFICADOS")
print(json.dumps(pedido, indent=2))
print(json.dumps(pago, indent=2))
print("RESULTADO: OK")
