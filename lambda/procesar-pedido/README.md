# Procesamiento asincrono de pedidos

Funcion AWS Lambda desarrollada en Python 3.12.

## Funcionamiento

1. ms-pedidos publica un evento PEDIDO_CREADO en Amazon SQS.
2. Event Source Mapping activa automaticamente Lambda.
3. Lambda valida los datos del evento.
4. El resultado se registra en Amazon CloudWatch.
5. Los mensajes fallidos pueden reintentarse y llegar a la DLQ.

## Configuracion

- Funcion: tienda-procesar-pedido
- Cola: tienda-pedidos-eventos
- DLQ: tienda-pedidos-dlq
- Memoria: 128 MB
- Timeout: 10 segundos
- Batch size: 5
- ReportBatchItemFailures habilitado
- Retencion de logs: 7 dias

## Pruebas locales

Desde lambda/procesar-pedido:

python -m unittest discover -s tests -v

## Resultados verificados

- 6 pruebas unitarias exitosas.
- Procesamiento automatico de un pedido real.
- Integracion Java, PostgreSQL, Pagos, SQS y Lambda.
- Registro exitoso en CloudWatch.

## Limitaciones

SQS puede entregar mensajes duplicados.
La funcion valida y registra eventos, pero no realiza cobros
ni modifica el estado del pedido.
