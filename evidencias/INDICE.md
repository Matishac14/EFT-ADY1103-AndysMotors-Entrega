# Índice de evidencias, corrida del 11-dic-2026

Simulación `simular_incidente.py --velocidad 12` (1 min real = 12 min del incidente).
Inicio real: **14:17:57** (hora local, UTC-3). La bitácora guarda la hora en UTC (`17:17:57Z`).
Fuente de las capturas: grabaciones de pantalla de la misma corrida, cruzadas con `bitacoras/bitacora_incidente_20261211-171757.csv`.
Las capturas y GIF están sin texto agregado; la fase, la hora real, la hora del incidente y el último evento de la bitácora se documentan en tablas (aquí y en la sección 4.7 del README).

## Línea de tiempo (bitácora, hora local)

| Hora real | Min | Incidente | Evento |
|---|---|---|---|
| 14:17:57 | 0,0 | 09:00 | Inicio, tráfico normal |
| 14:23:58 | 6,0 | 10:12 | `agenda_silenciosa` ON |
| 14:25:27 | 7,5 | 10:30 | Correo masivo: sube el tráfico |
| 14:28:22 | 10,4 | 11:05 | `db_lenta` ON |
| 14:31:18 | 13,3 | 11:40 | `gateway_lento` ON |
| 14:33:47 | 15,8 | 12:10 | `crm_huerfano` ON |
| 14:35:27 | 17,5 | 12:30 | `gateway_rechazos` ON |
| 14:36:43 | 18,8 | 12:45 | Pagos lentos (hito) |
| 14:39:37 | 21,7 | 13:20 | Detección (hito) |
| 14:40:52 | 22,9 | 13:35 | Nivel 1 (hito) |
| 14:42:07 | 24,2 | 13:50 | `db_lenta` OFF |
| 14:43:22 | 25,4 | 14:05 | `gateway_lento` OFF |
| 14:44:38 | 26,7 | 14:20 | `gateway_rechazos` OFF |
| 14:45:53 | 27,9 | 14:35 | `crm_huerfano` OFF |
| 14:47:07 | 29,2 | 14:50 | `agenda_silenciosa` OFF (rollback) |
| 14:48:47 | 30,8 | 15:10 | Cierre |

## Trazabilidad de la alarma (falla → alarma → correo SNS)

| Alarma | Falla activada | Correo SNS (UTC) | Demora | Captura |
|---|---|---|---|---|
| Agenda-Silenciosa | 14:23:58 | 17:25:53 | ~1 min 55 s | 08, 09 |
| Pagos-Latencia | 14:31:18 | 17:32:28 | ~1 min 10 s | 12, 13 |
| Pagos-Rechazos | `gateway_rechazos` a las 14:35:27 | 17:31:44 | se disparó **antes** de la falla | 11 |
| CRM-Oportunidades-Huérfanas | 14:33:47 | no capturado | el panel la muestra en ALARM a las 14:37 | 16 |
| Recuperación (OK) Agenda-Silenciosa | rollback 14:47:07 | 17:49:53 | ~2 min 46 s | 24, 25 |

Pagos-Rechazos se activó con 11 rechazos en 5 min (umbral ≥ 10), con el tráfico de la campaña ya activo y antes de `gateway_rechazos`. El umbral queda cerca del nivel normal (4 % de rechazo) bajo carga alta. Hay que decirlo y justificarlo en el informe.

## Capturas (`capturas/`)

| Fase | Archivos | Qué demuestran |
|---|---|---|
| ANTES | 01 a 04 | Los tres dashboards y CloudWatch en estado normal |
| DURANTE | 05 a 18 | Caída del agendamiento y CRM, ascenso de la pérdida, alarmas y correos SNS |
| DESPUÉS | 19 a 25 | Recuperación de los dashboards, alarmas en OK y correo de recuperación |

La captura 12 muestra la ficha de la alarma con el panel sin refrescar: aún dice OK. Sirve para documentar descripción y umbral, no el disparo.

### Detalle por captura

| N.º | Fase | Qué muestra | Hora real | Hora del incidente | Último evento |
|---|---|---|---|---|---|
| [01](capturas/01_antes_negocio_agendamiento_100pct.jpg) | ANTES | Grafana Negocio: agendamiento 100% y oportunidades vinculadas 100% | 14:19:02 | 09:13 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [02](capturas/02_antes_infraestructura_cpu_ram_normal.jpg) | ANTES | Grafana Infraestructura: CPU y RAM normales, sin 5xx | 14:19:12 | 09:15 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [03](capturas/03_antes_costos_perdida_cero.jpg) | ANTES | Grafana Costos: pérdida acumulada en 0 CLP | 14:19:22 | 09:17 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [04](capturas/04_antes_cloudwatch_sin_fallas.jpg) | ANTES | CloudWatch unificado: 0 eventos de falla | 14:20:02 | 09:25 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [05](capturas/05_durante_negocio_agenda_949pct_inicio_falla.jpg) | DURANTE | Negocio: agendamiento cae a 94,9% al activarse agenda_silenciosa | 14:24:20 | 10:16 | 10:12 agenda_silenciosa ON |
| [06](capturas/06_durante_negocio_agenda_4pct.jpg) | DURANTE | Negocio: agendamiento cae a 4% (responde 201 sin guardar) | 14:25:50 | 10:34 | 10:30 campaña: tráfico sube |
| [07](capturas/07_durante_costos_inicio_perdida.jpg) | DURANTE | Costos: la pérdida acumulada empieza a subir (CLP 3,98 M) | 14:24:50 | 10:22 | 10:12 agenda_silenciosa ON |
| [08](capturas/08_durante_cloudwatch_28_eventos_agenda.jpg) | DURANTE | CloudWatch: 28 agendamientos descartados y alarma Agenda-Silenciosa en ALARM | 14:26:20 | 10:40 | 10:30 campaña: tráfico sube |
| [09](capturas/09_durante_email_sns_alarma_agenda_silenciosa.jpg) | DURANTE | Notificación SNS: ALARM Agenda-Silenciosa (17:25:53 UTC) | 14:26:30 | 10:42 | 10:30 campaña: tráfico sube |
| [10](capturas/10_durante_infra_db_lenta_latencia.jpg) | DURANTE | Infraestructura: latencia y tráfico con db_lenta + campaña activas | 14:29:40 | 11:20 | 11:05 db_lenta ON |
| [11](capturas/11_durante_email_sns_alarma_pagos_rechazos.jpg) | DURANTE | Notificación SNS: ALARM Pagos-Rechazos (17:31:44 UTC) | 14:32:11 | 11:50 | 11:40 gateway_lento ON |
| [12](capturas/12_durante_cloudwatch_ficha_alarma_pagos_latencia.jpg) | DURANTE | CloudWatch: ficha de la alarma Pagos-Latencia (umbral 5 por 5 min, SLO p95 <= 2 s); panel sin refrescar, aún muestra OK | 14:34:51 | 12:22 | 12:10 crm_huerfano ON |
| [13](capturas/13_durante_email_sns_alarma_pagos_latencia.jpg) | DURANTE | Notificación SNS: ALARM Pagos-Latencia (17:32:28 UTC) | 14:35:01 | 12:24 | 12:10 crm_huerfano ON |
| [14](capturas/14_durante_negocio_crm_huerfano_244pct.jpg) | DURANTE | Negocio: oportunidades vinculadas caen (crm_huerfano), agenda sigue en 0% | 14:35:31 | 12:30 | 12:30 gateway_rechazos ON |
| [15](capturas/15_durante_costos_270M.jpg) | DURANTE | Costos: pérdida acumulada CLP 270 M con desglose por causa | 14:36:21 | 12:40 | 12:30 gateway_rechazos ON |
| [16](capturas/16_durante_cloudwatch_4_alarmas_en_alarm.jpg) | DURANTE | CloudWatch: las 4 alarmas en ALARM (327 / 131 / 220 / 19 eventos) | 14:37:41 | 12:56 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| [17](capturas/17_durante_negocio_pico_incidente_0pct_0pct.jpg) | DURANTE | Negocio: pico del incidente, agendamiento 0% y CRM 0% | 14:38:41 | 13:08 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| [18](capturas/18_durante_costos_410M.jpg) | DURANTE | Costos: pérdida acumulada CLP 410 M (pico en pantalla de la simulacion) | 14:39:41 | 13:20 | 13:20 DETECCIÓN: la sucursal Maipú reporta clientes sin agenda |
| [19](capturas/19_despues_infraestructura_recuperada.jpg) | DESPUÉS | Infraestructura: latencia y errores vuelven a la normalidad | 14:45:53 | 14:35 | 14:35 crm_huerfano OFF |
| [20](capturas/20_despues_negocio_crm_recuperandose_585pct.jpg) | DESPUÉS | Negocio: CRM vinculando de nuevo (58,5%), agenda aún en 0% | 14:47:23 | 14:53 | 14:50 agenda_silenciosa OFF |
| [21](capturas/21_despues_negocio_agenda_989pct.jpg) | DESPUÉS | Negocio: agendamiento se recupera tras el rollback (98,9%) | 14:49:03 | 15:13 | 15:10 Cierre del incidente |
| [22](capturas/22_despues_negocio_100pct_recuperado.jpg) | DESPUÉS | Negocio: agendamiento 100% y CRM 100% | 14:49:23 | 15:17 | 15:10 Cierre del incidente |
| [23](capturas/23_despues_cloudwatch_alarmas_aun_en_alarm.jpg) | DESPUÉS | CloudWatch: alarmas aún en ALARM hasta completar la ventana de evaluación | 14:49:53 | 15:23 | 15:10 Cierre del incidente |
| [24](capturas/24_despues_email_sns_ok_agenda_silenciosa.jpg) | DESPUÉS | Notificación SNS: OK Agenda-Silenciosa (recuperación) | 14:50:13 | 15:27 | 15:10 Cierre del incidente |
| [25](capturas/25_despues_cloudwatch_4_alarmas_ok.jpg) | DESPUÉS | CloudWatch: las 4 alarmas vuelven a OK, serie completa del incidente | 14:50:53 | 15:35 | 15:10 Cierre del incidente |

### Capturas adicionales (grabación de las 15:17, tras la simulación)

| N.º | Qué muestra |
|---|---|
| [28](capturas/28_prometheus_targets_8_visibles.jpg) | Prometheus `/targets`: `andys-plataformas` 6/6, `haproxy` 1/1 y `node` 1/1 UP (8 de 9 visibles) |
| [29](capturas/29_promql_requests.jpg) | PromQL de requests por servicio, en el editor de panel de Grafana |
| [30](capturas/30_promql_5xx.jpg) | PromQL de errores 5xx por servicio |
| [46](capturas/46_promql_cpu_host.jpg) | PromQL de CPU del host (5,17 %) |
| [47](capturas/47_promql_ram_host.jpg) | PromQL de RAM del host (25,5 %) |
| [48](capturas/48_promql_costos_perdida_total.jpg) | Consulta de pérdida total, dashboard Costos (CLP 462.519.526 en esa ventana) |
| [49](capturas/49_promql_negocio_crm_vinculadas.jpg) | Consulta de oportunidades vinculadas, dashboard Negocio |
| [50](capturas/50_despues_cloudwatch_dashboard_totales.jpg) | CloudWatch unificado: 4 alarmas en OK y totales 317 / 541 / 211 / 129 |
| [27](capturas/27_ec2_instancias_app_monitoreo.jpg) | EC2: `app` y `monitoreo` Running |
| [31](capturas/31_promql_latencia_p95_panel.jpg) | Latencia p95 servicios vs dependencias |
| [33](capturas/33_logs_insights_warn_error.jpg) | Logs Insights warn/error |
| [34](capturas/34_metricas_personalizadas_andysmotors_negocio.jpg) | Métricas `AndysMotors/Negocio` |
| [38](capturas/38_umbrales_grafana_infra_cpu.jpg) | Umbrales CPU (70 / 80) |
| [39](capturas/39_umbrales_grafana_negocio.jpg) | Umbrales Agenda (95 / 99) |
| [51](capturas/51_log_groups_retencion_filtros.jpg) | Log group: retención 2 semanas, 5 filtros |
| [52](capturas/52_umbrales_grafana_infra_disco.jpg) | Umbrales Disco (70 / 85) |
| [37](capturas/37_sns_suscripcion_confirmada.png) | SNS suscripción confirmada (cuenta alumno visible) |
| [41](capturas/41_tags_ec2_app.png) | Tags FinOps EC2 `app` (cuenta alumno visible) |
| [53](capturas/53_cost_explorer_servicios.png) | Cost Explorer por Service (cuenta alumno visible) |
| [31 Graph](capturas/31_promql_latencia_p95.jpg) | PromQL latencia p95 (Graph) |
| [32](capturas/32_promql_dependencia_gateway.jpg) | PromQL dependencia |
| [40](capturas/40_umbrales_grafana_costos.jpg) | Umbrales Costos |

## GIFs (`gifs/`)

| Archivo | Dashboard |
|---|---|
| `gif_negocio_agendamiento_y_crm.gif` | Negocio: 100 % → 4 % → 0 % → recuperación |
| `gif_infraestructura_latencia_y_recuperacion.gif` | Infraestructura: latencia p95, tráfico y recuperación |
| `gif_costos_perdida_acumulada.gif` | Costos: pérdida de 0 a CLP 410 M |
| `gif_cloudwatch_trazabilidad_alarmas.gif` | CloudWatch unificado: eventos y alarmas |

## Notas para el informe

- Los montos de Costos corresponden a la simulación acelerada ×12 con alto volumen y sin descuento del 44 % de recontacto. No son comparables 1 a 1 con el post-mortem (CLP 154.843.440).
- Se recortó el navegador de las capturas (URL, pestañas, cuenta AWS, bandeja de correo). Los correos SNS muestran solo el mensaje abierto.

### Evidencias adicionales (cierre)

| N.º | Qué muestra |
|---|---|
| [28](capturas/28_prometheus_targets_9_up.png) | Prometheus `/targets` **9/9 UP** |
| [35](capturas/35_email_sns_ok_crm_oportunidades_huerfanas.png) | SNS OK: CRM-Oportunidades-Huérfanas |
| [42](capturas/42_tags_ec2_monitoreo.png) | Tags FinOps EC2 `monitoreo` |
