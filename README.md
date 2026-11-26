# Tienda - Infraestructura Cloud Native

Evaluacion Parcial 3 - JVY0101
Duoc UC

## Descripcion

Infraestructura para una aplicacion de tienda basada en microservicios,
desarrollada con Java 17 y Spring Boot, utilizando PostgreSQL,
Docker y servicios de Amazon Web Services.

## Microservicios

| Servicio | Puerto | Base de datos |
|---|---|---|
| ms-productos | 8083 | catalogo_db |
| ms-pagos | 8084 | pagos_db |
| ms-pedidos | 8085 | pedidos_db |
| ms-usuarios | 8086 | usuarios_db |

## Tecnologias

- Java 17
- Spring Boot
- PostgreSQL 16
- Docker
- Docker Compose
- Docker Swarm
- Amazon EC2
- Amazon ECR
- AWS CLI
- PowerShell
- Git y GitHub

## Arquitectura

La aplicacion se ejecuta en un cluster Docker Swarm compuesto
por dos instancias Amazon EC2 Ubuntu 24.04.

### Manager

- ms-pedidos
- ms-pagos
- PostgreSQL
- Segunda replica de ms-productos

### Worker

- ms-usuarios
- Primera replica de ms-productos

La comunicacion interna se realiza mediante una red Overlay.
Docker Swarm administra las replicas y el enrutamiento.

La distribucion de los microservicios puede cambiar segun
las decisiones del orquestador.

## Estructura del repositorio

- docker-compose.yml: despliegue local.
- docker-stack.yml: despliegue en Docker Swarm.
- database/init.sql: inicializacion de bases de datos.
- scripts/install-docker.sh: instalacion automatica de Docker.
- scripts/provision-ec2.ps1: aprovisionamiento de instancias.
- scripts/configure-swarm.ps1: configuracion del cluster.
- .env.example: ejemplo de configuracion local.
- .gitignore: exclusion de credenciales y archivos privados.
- .gitattributes: configuracion de finales de linea.

## Requisitos

- Docker Desktop.
- AWS CLI configurado.
- Credenciales temporales de AWS Academy.
- Llave SSH autorizada.
- Grupo de seguridad configurado.
- Imagenes de los microservicios disponibles.

## Aprovisionamiento EC2

Guardar el identificador del grupo de seguridad en:

docs/security-group-id.txt

Validar el aprovisionamiento:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/provision-ec2.ps1

Crear las instancias:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/provision-ec2.ps1 -Deploy

El script evita duplicar instancias existentes y configura
discos de 20 GB para nuevas instancias.

## Configuracion Docker Swarm

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/configure-swarm.ps1

El script comprueba Docker, inicializa el Manager cuando
corresponde e incorpora el Worker al cluster.

## Despliegue en AWS

Las imagenes de los cuatro microservicios se almacenan
en Amazon ECR mediante etiquetas inmutables.

Antes del despliegue se requiere:

- Autenticacion de Docker en Amazon ECR.
- Configuracion de REGISTRY e IMAGE_TAG.
- Creacion del secreto tienda_db_password.
- Disponibilidad del archivo database/init.sql.

Ejecutar desde el Manager con las variables configuradas:

    sudo --preserve-env=REGISTRY,IMAGE_TAG docker stack deploy --with-registry-auth -c docker-stack.yml tienda

Consultar servicios:

    sudo docker stack services tienda

Consultar nodos:

    sudo docker node ls

## Escalabilidad horizontal

    sudo docker service scale tienda_ms-productos=2

Se verifico el funcionamiento de dos replicas distribuidas
entre el Manager y el Worker.

## Pruebas realizadas

- Compilacion y construccion de cuatro imagenes Docker.
- Despliegue local con Docker Compose.
- Despliegue distribuido en Amazon EC2.
- Conexion de los microservicios con PostgreSQL.
- Doce consultas HTTP exitosas desde ambos nodos.
- Creacion de pedidos y registro automatico de pagos.
- Escalado horizontal de ms-productos.
- Veinte consultas HTTP exitosas despues del escalado.
- Verificacion automatizada del cluster existente.

## Seguridad

- Credenciales excluidas del repositorio.
- Contrasena de PostgreSQL administrada mediante Docker Secrets.
- Base de datos sin puerto publicado.
- Acceso SSH restringido mediante grupo de seguridad.
- Comunicacion interna mediante red Overlay.
- Etiquetas inmutables en Amazon ECR.

## Limitaciones

El cluster cuenta con un unico Manager y una unica instancia
de PostgreSQL. Por lo tanto, no ofrece alta disponibilidad
completa ante la perdida de estos componentes.

La configuracion automatizada desde cero y las pruebas
automatizadas de codigo requieren validacion adicional.

## Estado del proyecto

- Dockerizacion: implementada.
- Docker Compose: implementado y probado.
- Amazon EC2: implementado.
- Amazon ECR: implementado.
- Docker Swarm: implementado y probado.
- Escalabilidad horizontal: probada.
- Amazon SQS: pendiente.
- AWS Lambda: pendiente.
- API Gateway: pendiente.
- CI/CD: pendiente.
