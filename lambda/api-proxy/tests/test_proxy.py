import unittest
from unittest.mock import patch, MagicMock
from lambda_function import lambda_handler, obtener_puerto


class TestApiProxy(unittest.TestCase):

    def evento(self, ruta, metodo="GET"):
        return {
            "rawPath": ruta,
            "rawQueryString": "",
            "requestContext": {
                "http": {"method": metodo}
            }
        }

    def test_productos(self):
        self.assertEqual(obtener_puerto("/api/productos"), 8083)

    def test_pagos(self):
        self.assertEqual(obtener_puerto("/api/pagos"), 8084)

    def test_pedidos(self):
        self.assertEqual(obtener_puerto("/api/pedidos"), 8085)

    def test_usuarios(self):
        self.assertEqual(obtener_puerto("/api/usuarios"), 8086)

    def test_subruta(self):
        self.assertEqual(obtener_puerto("/api/pedidos/1"), 8085)

    def test_ruta_no_permitida(self):
        resultado = lambda_handler(self.evento("/admin"), None)
        self.assertEqual(resultado["statusCode"], 404)

    def test_metodo_no_permitido(self):
        resultado = lambda_handler(
            self.evento("/api/productos", "TRACE"), None
        )
        self.assertEqual(resultado["statusCode"], 405)

    def test_ruta_invalida(self):
        resultado = lambda_handler(
            self.evento("/api/productos/../admin"), None
        )
        self.assertEqual(resultado["statusCode"], 400)

    @patch.dict("os.environ", {"BACKEND_HOST": "127.0.0.1"})
    @patch("lambda_function.cliente.open")
    def test_proxy_exitoso(self, abrir):
        backend = MagicMock()
        backend.status = 200
        backend.headers = {"Content-Type": "application/json"}
        backend.read.return_value = b"[]"

        abrir.return_value.__enter__.return_value = backend

        resultado = lambda_handler(
            self.evento("/api/productos"), None
        )

        self.assertEqual(resultado["statusCode"], 200)
        self.assertEqual(resultado["body"], "[]")
        solicitud = abrir.call_args.args[0]
        self.assertEqual(
            solicitud.full_url,
            "http://127.0.0.1:8083/api/productos"
        )


if __name__ == "__main__":
    unittest.main()
