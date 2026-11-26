# Tienda - Infraestructura Cloud Native

Evaluacion Parcial 3 - JVY0101
Diseno y Construccion de Soluciones Nativas en Nube
Duoc UC

## Arquitectura

Sistema distribuido compuesto por cuatro microservicios:

| Microservicio | Puerto |
|---|---|
| Productos | 8083 |
| Pagos | 8084 |
| Pedidos | 8085 |
| Usuarios | 8086 |

## Tecnologias

- Java 17
- Spring Boot
- PostgreSQL
- Docker
- Docker Compose
- Docker Swarm
- Amazon EC2
- Amazon ECR

## Estructura

- scripts/: automatizacion de infraestructura.
- database/: inicializacion de bases de datos.
- docs/: documentacion tecnica.
- docker-compose.yml: orquestacion local.

## Seguridad

Las credenciales se administran fuera del codigo fuente.
No se incluyen contrasenas, claves privadas ni tokens.

## Estado

- Dockerizacion de microservicios: completada.
- Docker Compose local: implementado y probado.
- Aprovisionamiento EC2: implementado.
- Cluster Docker Swarm: configurado.
- Repositorios Amazon ECR: creados.
- Despliegue cloud: en desarrollo.
- CI/CD: pendiente.
- Integracion SQS, Lambda y API Gateway: pendiente.

