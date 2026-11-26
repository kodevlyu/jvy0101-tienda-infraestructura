import json
import unittest

from lambda_function import procesar_pedido, lambda_handler


class TestProcesarPedido(unittest.TestCase):

    def setUp(self):
        self.evento = {
            "eventId": "a7c03815-4652-407e-9bea-e9a90ada01f2",
            "tipo": "PEDIDO_CREADO",
            "pedidoId": 2,
            "total": 15990,
            "estado": "PENDIENTE",
            "origen": "ms-pedidos",
            "fecha": "2026-11-26T21:01:38Z"
        }

    def test_pedido_valido(self):
        resultado = procesar_pedido(self.evento)
        self.assertEqual(resultado["resultado"], "PROCESADO")
        self.assertEqual(resultado["pedidoId"], 2)
        self.assertEqual(resultado["total"], "15990")

    def test_total_invalido(self):
        self.evento["total"] = -100

        with self.assertRaises(ValueError):
            procesar_pedido(self.evento)

    def test_campo_faltante(self):
        del self.evento["pedidoId"]

        with self.assertRaises(ValueError):
            procesar_pedido(self.evento)

    def test_tipo_invalido(self):
        self.evento["tipo"] = "DESCONOCIDO"

        with self.assertRaises(ValueError):
            procesar_pedido(self.evento)

    def test_handler_exitoso(self):
        evento_sqs = {
            "Records": [{
                "messageId": "mensaje-1",
                "body": json.dumps(self.evento)
            }]
        }

        resultado = lambda_handler(evento_sqs, None)

        self.assertEqual(
            resultado["batchItemFailures"], []
        )

    def test_handler_fallo_parcial(self):
        evento_sqs = {
            "Records": [
                {
                    "messageId": "mensaje-valido",
                    "body": json.dumps(self.evento)
                },
                {
                    "messageId": "mensaje-invalido",
                    "body": "{}"
                }
            ]
        }

        resultado = lambda_handler(evento_sqs, None)

        self.assertEqual(
            resultado["batchItemFailures"],
            [{"itemIdentifier": "mensaje-invalido"}]
        )


if __name__ == "__main__":
    unittest.main()