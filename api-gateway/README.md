# API Gateway - Tienda JVY0101

## Objetivo

Proporcionar un punto de entrada HTTPS protegido para los
microservicios desplegados en Docker Swarm.

## Arquitectura

Cliente REST -> API Gateway -> Lambda Proxy -> Docker Swarm.

La autenticacion utiliza AWS IAM y Signature Version 4.

Lambda Proxy se conecta a la VPC y accede a los microservicios
mediante la direccion IP privada del nodo manager.

## Endpoints

| Endpoint | Microservicio | Puerto |
|---|---|---|
| /api/productos | Productos | 8083 |
| /api/categorias | Productos | 8083 |
| /api/pagos | Pagos | 8084 |
| /api/pedidos | Pedidos | 8085 |
| /api/usuarios | Usuarios | 8086 |
| /api/direcciones | Usuarios | 8086 |

## Seguridad

- Comunicacion HTTPS.
- Autorizacion AWS IAM.
- Solicitudes firmadas mediante Signature V4.
- Backend sin puertos de aplicacion abiertos a Internet.
- Security Group exclusivo para Lambda Proxy.
- Validacion de rutas y metodos HTTP.
- Limites de solicitudes en API Gateway.

## Instalacion de dependencias

python -m pip install -r api-gateway/requirements.txt

## Pruebas autenticadas

python api-gateway/test_gateway.py URL_API_GATEWAY

## Prueba integral

python api-gateway/test_end_to_end.py URL_API_GATEWAY

Esta prueba crea un pedido nuevo y verifica su pago asociado.
La publicacion y procesamiento del evento se verifican
mediante los registros de Java y CloudWatch.

## Verificar un pedido existente

python api-gateway/verificar_pedido.py URL_API_GATEWAY ID_PEDIDO

## Resultados

- 9 pruebas unitarias de Lambda Proxy aprobadas.
- 6 endpoints internos con HTTP 200.
- 6 endpoints autenticados con HTTP 200.
- Solicitud sin autenticacion rechazada con HTTP 403.
- Creacion de pedido con HTTP 201.
- Registro automatico del pago verificado.
- Publicacion y consumo de eventos SQS verificados.
- Cola principal y DLQ sin mensajes pendientes.

## Limitaciones

El proxy depende de la direccion privada del nodo manager.
La arquitectura no proporciona alta disponibilidad completa.

La autorizacion IAM protege el acceso a la API, pero no
implementa permisos de negocio individuales por usuario.

Las credenciales de AWS Academy son temporales y deben
renovarse cuando expire la sesion.
