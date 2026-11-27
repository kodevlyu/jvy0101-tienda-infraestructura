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

    sudo --preserve-env=REGISTRY,IMAGE_TAG,PEDIDOS_IMAGE_TAG,SQS_QUEUE_URL docker stack deploy --with-registry-auth -c docker-stack.yml tienda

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
- Amazon SQS: implementado y probado.
- AWS Lambda: implementado y probado.
- API Gateway: implementado y probado.
- CI/CD: implementado y validado mediante despliegue automatico.

## Automatizacion de servicios AWS

La infraestructura incluye scripts PowerShell para
aprovisionar y reutilizar recursos en AWS Academy.

### Orden de ejecucion

1. Configurar credenciales temporales de AWS Academy.
2. Configurar el Security Group de Docker Swarm.
3. Ejecutar provision-ec2.ps1 con el parametro -Deploy.
4. Ejecutar configure-swarm.ps1.
5. Ejecutar provision-sqs.ps1.
6. Ejecutar provision-lambda.ps1.
7. Construir y publicar las imagenes en Amazon ECR.
8. Configurar el secreto de PostgreSQL y desplegar Docker Swarm.
9. Ejecutar provision-api-gateway.ps1.
10. Ejecutar las pruebas autenticadas.

Los scripts reutilizan recursos existentes cuando corresponde.
No eliminan automaticamente los recursos desplegados.

### Servicios integrados

- Amazon EC2: nodos manager y worker.
- Amazon ECR: almacenamiento de imagenes Docker.
- Amazon SQS: mensajeria asincrona.
- AWS Lambda: procesamiento de eventos de pedidos.
- API Gateway: punto de entrada HTTPS autenticado.
- Lambda Proxy: acceso privado a los microservicios.
- Amazon CloudWatch: registros de ejecucion.

### Variables para Docker Stack

- REGISTRY: direccion del registro Amazon ECR.
- IMAGE_TAG: etiqueta de las imagenes base.
- PEDIDOS_IMAGE_TAG: etiqueta de la imagen de pedidos.
- SQS_QUEUE_URL: URL de la cola de eventos.

### Pruebas realizadas

- Docker Compose con cuatro microservicios y PostgreSQL.
- Docker Swarm con un manager y un worker.
- Escalado del microservicio productos a dos replicas.
- Comunicacion REST entre pedidos y pagos.
- Publicacion y consumo automatico de eventos SQS.
- 6 pruebas unitarias del consumidor Lambda.
- 9 pruebas unitarias de Lambda Proxy.
- 6 endpoints autenticados mediante API Gateway.
- Rechazo HTTP 403 de solicitudes sin autenticacion.
- Integracion End-to-End de pedidos, pagos, SQS y Lambda.

### Documentacion adicional

Consultar api-gateway/README.md para conocer los endpoints,
la autenticacion IAM y las instrucciones de pruebas.

### Limitaciones

La arquitectura corresponde a un entorno academico.
Existe un unico manager y una unica instancia de PostgreSQL.
El proxy depende de la direccion privada del manager.

Los scripts fueron probados sobre recursos existentes.
El aprovisionamiento integral desde cero no ha sido validado.

Las credenciales de AWS Academy son temporales.
No deben almacenarse en el repositorio.

La mensajeria SQS puede entregar eventos duplicados.
El consumidor registra el procesamiento, pero no implementa
idempotencia persistente ni realiza cobros bancarios reales.

## Despliegue continuo mediante GHCR

GitHub Actions compila, ejecuta pruebas, construye las imagenes
Docker y publica las versiones exitosas de develop en GHCR.

El nodo manager de AWS utiliza systemd para detectar nuevas
versiones cada seis minutos y desplegarlas en Docker Swarm.

### Archivos de automatizacion

- scripts/cd/deploy.py: deteccion y despliegue de versiones.
- scripts/cd/provision-cloud.sh: aprovisionamiento de SQS.
- scripts/cd/tienda-cd.service: servicio de despliegue.
- scripts/cd/tienda-cd.timer: ejecucion periodica.

### Instalacion en el nodo manager

Desde el directorio que contiene los cuatro archivos:

    sudo mkdir -p /opt/tienda-cd
    sudo install -m 750 deploy.py /opt/tienda-cd/deploy.py
    sudo install -m 750 provision-cloud.sh /opt/tienda-cd/provision-cloud.sh
    sudo install -m 644 tienda-cd.service /etc/systemd/system/tienda-cd.service
    sudo install -m 644 tienda-cd.timer /etc/systemd/system/tienda-cd.timer
    sudo systemctl daemon-reload

Se requiere AWS CLI, Docker Swarm, Python 3, LabRole y
autenticacion previa en GHCR con permisos de lectura.

    sudo systemctl enable --now tienda-cd.timer

### Validacion

    sudo systemctl list-timers --all
    sudo journalctl -u tienda-cd.service --no-pager
    sudo docker service ls

El despliegue automatico fue validado con el commit 4d374dc
del microservicio productos, ejecucion numero 4 de GitHub Actions.

El servicio mantuvo dos replicas activas al finalizar la
actualizacion y respondio correctamente con HTTP 200.

### Consideraciones operativas

- Las credenciales temporales de AWS no se almacenan en GitHub.
- El token de lectura de GHCR debe renovarse antes de expirar.
- El laboratorio puede detener las instancias al finalizar la sesion.
- PostgreSQL utiliza almacenamiento persistente.
- La politica de reinicio any permite recuperar servicios.
- El despliegue inicial mediante ECR se conserva como alternativa.
- No se debe redesplegar el stack inicial sobre las versiones GHCR
  sin revisar previamente las imagenes configuradas.
- La arquitectura no garantiza disponibilidad continua ante
  la perdida del nodo manager o de PostgreSQL.
