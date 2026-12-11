# Dashboard CloudWatch (manual)

Terraform no crea el dashboard en la consola. Usa este template como guía:

1. CloudWatch → Dashboards → Create dashboard.
2. Abre [`incidente-unificado.json.tftpl`](./incidente-unificado.json.tftpl) y sustituye a mano:
   `${namespace}`, `${region}`, `${log_group}`, `${alarm_*_arn}`
   con los valores de `terraform output` / ARNs de las alarmas en la consola.
3. Pega el JSON resultante en el editor del dashboard (o importa widget a widget).

El cuerpo del dashboard centraliza: estado de las 4 alarmas SNS, eventos de falla acumulados, evolución temporal y tabla de trazabilidad de logs `warn`/`error`.
