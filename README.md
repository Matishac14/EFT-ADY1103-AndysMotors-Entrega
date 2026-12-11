# Plan de observabilidad para Andys Motors: informe técnico ejecutivo

| Campo | Valor |
|---|---|
| **Evaluación** | Evaluación Final Transversal ADY1103 — Monitoreo y Observabilidad |
| **Caso** | Post-mortem INC-2026-1114, «Sábado de agendas fantasma» |
| **Estudiante** | Matías Fernández Z. |
| **Sección** | 001V |
| **Fecha** | 11 de diciembre de 2026 |

---

## Declaración de uso de Inteligencia Artificial

Sí se utilizó IA generativa.

| Elemento | Detalle |
|---|---|
| **Herramienta** | Cursor, con su agente de IA conversacional (modo agente, con acceso al repositorio y a la terminal) |
| **Propósito** | Apoyo en: (1) Terraform y *user_data* de las dos EC2; (2) archivos de configuración de Prometheus, Grafana y CloudWatch Agent; (3) consultas PromQL y expresiones de los dashboards; (4) diagnóstico de errores en el laboratorio (SSM, targets de Prometheus, paneles sin datos); (5) análisis de las grabaciones de pantalla con ffmpeg y cruce con la bitácora para generar las capturas y GIF; (6) redacción y estructura de este informe |
| **Qué hizo el estudiante** | Desplegó la infraestructura, ejecutó cada comando en AWS, confirmó la suscripción SNS, importó los dashboards, ejecutó la simulación, grabó las pantallas y validó los resultados contra el post-mortem |

**Prompts utilizados** (resumen fiel de las instrucciones dadas al agente, en orden cronológico):

1. "en base al Terraform del caso, adecúalo para crear 2 instancias (app y monitoreo); deja manual la configuración de los agentes (CloudWatch Agent, node_exporter) y de los dashboards (Prometheus/Grafana/CloudWatch)"
2. "vamos con los comandos para levantar las aplicaciones tanto agente cloudwatch como prometheus y grafana"
3. "ejecute todos los comandos, pero [salida de la terminal con 0/9 targets UP]"
4. "en aws me faltaria alguna configuración?"
5. "pegue este dashboard pero me arroja error [JSON del dashboard de CloudWatch]"
6. "dime todas las evidencias que necesito sacar, tanto screenshot como de las grabaciones"
7. "vamos con el script completo para que dure 1 hora y poder sacar las evidencias del antes, durante y después"
8. "100 * ((sum(rate(agendamientos_confirmados_total[2m])) or vector(0)) / clamp_min(...)) esta de grafana no me aparece nada"
9. "analiza los 3 json y dime si debemos corregir algo" y "dame los 3 json corregidos"
10. "ahora con el cruce de la bitacora y los videos genera las evidencias correspondientes"
11. "en base a estas evidencias y el caso, ordena el repositorio y genera el informe base del README"

---

## Índice

1. [Introducción](#1-introducción)
2. [Planteamiento del problema](#2-planteamiento-del-problema)
3. [Objetivos de la observabilidad](#3-objetivos-de-la-observabilidad)
4. [Desarrollo de la solución](#4-desarrollo-de-la-solución)
5. [Resultados de la simulación](#5-resultados-de-la-simulación)
6. [Conclusiones](#6-conclusiones)
7. [Anexos](#7-anexos)

---

## 1. Introducción

**Andys Motors** comercializa vehículos nuevos y usados en cinco sucursales (Santiago Centro, Providencia, Maipú, Concepción y Viña del Mar). Su sitio web no vende: permite consultar el catálogo, solicitar contacto y **agendar visitas**. La venta la cierra un ejecutivo en el **CRM**, y la reserva o el pie se cobra en la plataforma de **Pagos**, que autoriza cada transacción con un proveedor externo.

El sábado 14 de noviembre de 2026, durante la Feria de Usados Certificados, cuatro fallas se encadenaron durante 4 h 38 min sin que se disparara ninguna alerta. El incidente (INC-2026-1114, Nivel 1) lo detectó una sucursal por el reclamo de clientes, y costó **CLP 154.843.440** (≈ USD 162.993).

Este informe presenta el plan de mejora que la Gerencia de Tecnología encargó al Ingeniero de Observabilidad e Infraestructura (acciones AC-1 a AC-7 del post-mortem). La solución integra los tres tipos de monitoreo que pide la evaluación:

| Tipo de monitoreo | Qué mide | Herramienta |
|---|---|---|
| **Infraestructura** | CPU, memoria, disco, red y métricas RED (tasa, errores, latencia) | Prometheus + node_exporter + Grafana |
| **Aplicación y negocio** | Agendamientos, oportunidades CRM, pagos; logs centralizados | CloudWatch Logs + filtros métricos + alarmas + SNS, y métricas de negocio en Grafana |
| **Costos** | Pérdida estimada en CLP y costo de observar | Dashboard de Costos en Grafana, etiquetado FinOps y proyección financiera |

La correlación entre los tres es la idea central: la infraestructura dice si los servidores están sanos, el negocio dice si el servicio cumple su función, y los costos traducen la falla a pesos por minuto.

---

## 2. Planteamiento del problema

### 2.1 Qué pasó (post-mortem)

| Hora | Falla (escenario) | Efecto |
|---|---|---|
| 10:12 | `agenda_silenciosa` | Agenda responde `201` sin guardar: 486 clientes con confirmación falsa |
| 11:05 | `db_lenta` | Consulta sin índice en la BD primaria: +300 a 900 ms en todas las plataformas |
| 11:40 | `gateway_lento` | El proveedor de pagos pasa de ~250 ms a 3 a 8 s |
| 12:10 | `crm_huerfano` | 163 oportunidades creadas sin cliente |
| 12:30 | `gateway_rechazos` | El antifraude rechaza ~45 % de los pagos (normal: 4 %) |
| 13:20 | Detección | La sucursal Maipú reporta clientes sin agenda |
| 14:50 | Rollback de Agenda | Fin del impacto (cierre a las 15:10) |

**Por qué no se vio:** CPU de EC2 ≤ 46 %, *health checks* en 200 y HAProxy en verde. Las métricas de negocio existían en `/metrics` pero nadie las recolectaba, y los logs JSON estaban en archivos locales sin centralizar. **Causa raíz:** observabilidad diseñada desde la infraestructura y no desde los resultados del negocio.

| Indicador de respuesta | Valor |
|---|---|
| MTTD (desde la primera falla) | 3 h 08 min |
| MTTA | 15 min |
| MTTR | 4 h 38 min |
| Alertas automáticas | 0 |

### 2.2 Acuerdos e indicadores de nivel de servicio afectados

Niveles corporativos adoptados desde la EP1 (post-mortem, sección 2.3), medidos en la ventana 10:00 a 15:00:

| SLI | SLO (horario comercial) | SLA | Observado en el incidente | Resultado |
|---|---|---|---|---|
| Disponibilidad técnica | ≥ 99,5 % | ≥ 99,0 % | 98,6 % global (Pagos: 85,9 %) | **SLO y SLA incumplidos** |
| Latencia p95, sitio web | ≤ 2 s | ≤ 3 s | 1,9 s | Al límite del SLO |
| Latencia p95, Pagos | ≤ 2 s | ≤ 3 s | 7,4 s | **SLO y SLA incumplidos** |
| Éxito de negocio, Agenda | ≥ 99 % | ≥ 98 % | **0 %** entre 10:12 y 14:50 | **SLO y SLA incumplidos** |

El presupuesto de error mensual de los tres SLO se consumió completo en un solo día.

Se adoptan sin cambios los niveles de la EP1.

### 2.3 Comportamiento anómalo simulado

La simulación reproduce el incidente con `simular_incidente.py --velocidad 12`: 1 minuto real equivale a 12 minutos del incidente, y la jornada de 09:00 a 15:10 dura 30,8 minutos. La corrida analizada en este informe comenzó a las **14:17:57** (hora local) del 11-dic-2026. Su bitácora está en [`evidencias/bitacoras/`](./evidencias/bitacoras/bitacora_incidente_20261211-171757.csv).

| Hora real | Min | Hora del incidente | Evento |
|---|---|---|---|
| 14:23:58 | 6,0 | 10:12 | `agenda_silenciosa` ON |
| 14:25:27 | 7,5 | 10:30 | Correo masivo: sube el tráfico |
| 14:28:22 | 10,4 | 11:05 | `db_lenta` ON |
| 14:31:18 | 13,3 | 11:40 | `gateway_lento` ON |
| 14:33:47 | 15,8 | 12:10 | `crm_huerfano` ON |
| 14:35:27 | 17,5 | 12:30 | `gateway_rechazos` ON |
| 14:42:07 a 14:47:07 | 24,2 a 29,2 | 13:50 a 14:50 | Se apagan las cinco fallas en el orden del post-mortem |
| 14:48:47 | 30,8 | 15:10 | Cierre |

Los volúmenes de la simulación son distintos a los del post-mortem (tráfico más alto y sin el descuento del 44 % de recontacto). **El patrón es el mismo**: las cifras del post-mortem se usan para la proyección financiera, y las de la simulación para demostrar que los dashboards y las alarmas detectan cada falla.

---

## 3. Objetivos de la observabilidad

**Objetivo general.** Reducir el tiempo de detección de fallas de negocio de horas a minutos, y cuantificar su costo en tiempo real.

| N.º | Objetivo específico | Acción del post-mortem | Indicador de logro |
|---|---|---|---|
| O1 | Ver la salud de la EC2 y las métricas RED de cada plataforma | AC-1 | Dashboard de Infraestructura con semáforo según SLO |
| O2 | Ver si el negocio funciona (agenda, CRM, pagos) y no solo si el proceso vive | AC-2 | Dashboard de Negocio con SLO comerciales |
| O3 | Traducir la falla a pesos perdidos por minuto | AC-3 | Dashboard de Costos y Pérdidas con los parámetros de la sección 4.2 del post-mortem |
| O4 | Centralizar los logs de las seis plataformas | AC-4 | Log group `/andysmotors/plataformas` y dashboard unificado en CloudWatch |
| O5 | Alertar en minutos y notificar al soporte | AC-5 | Cuatro alarmas con correo SNS |
| O6 | Atribuir el costo de la observabilidad | AC-6 | Taxonomía de etiquetas en todos los recursos |
| O7 | Justificar la inversión | AC-7 | Proyección financiera frente a la pérdida del incidente |

**Meta de detección:** pasar de un MTTD de 3 h 08 min a menos de 5 minutos para las fallas de negocio.

---

## 4. Desarrollo de la solución

### 4.1 Arquitectura integral

```mermaid
flowchart LR
  subgraph APP["EC2 app (t3.medium)"]
    P["6 plataformas + HAProxy<br/>:8081-8086, :8404"]
    L["logs JSON<br/>/var/log/andysmotors/"]
    N["node_exporter :9100"]
    A["CloudWatch Agent"]
    L --> A
  end
  subgraph MON["EC2 monitoreo (t3.small)"]
    PR["Prometheus :9090<br/>scrape 15 s, retención 7 d"]
    G["Grafana :3000<br/>3 dashboards"]
    PR --> G
  end
  subgraph CW["AWS CloudWatch"]
    LG["Log group<br/>/andysmotors/plataformas<br/>retención 14 d"]
    MF["Filtros métricos<br/>AndysMotors/Negocio"]
    AL["4 alarmas"]
    DB["Dashboard unificado"]
    LG --> MF --> AL
    MF --> DB
  end
  SNS["SNS andysmotors-alertas"]
  MAIL["Correo del soporte"]
  P -- "/metrics" --> PR
  N --> PR
  A --> LG
  AL --> SNS --> MAIL
```

| Decisión | Justificación |
|---|---|
| Dos EC2 separadas (app y monitoreo) | Si cae la app, el monitoreo sigue vivo y puede mostrarlo |
| Prometheus + Grafana (open source) | Métricas técnicas y de negocio con PromQL, sin costo de licencia |
| CloudWatch para logs, métricas personalizadas y alarmas | El log es la fuente del hecho de negocio ("descartado sin persistir"); las alarmas y SNS son nativos de AWS |
| Alarmas en CloudWatch y no en Prometheus | Aprovecha SNS para la notificación y evita operar Alertmanager |
| Infraestructura con Terraform | Reproducible y con etiquetas aplicadas automáticamente |

**Recursos desplegados con Terraform** (`terraform/`): 2 EC2 con AL2023 y disco cifrado, grupos de seguridad, grupo de logs, tema SNS con su suscripción, cinco filtros métricos y cuatro alarmas. Todo lo demás se configuró a mano con los archivos de [`observabilidad/`](./observabilidad/) por Session Manager (guía en [`implementacion/CONFIG-SSM.md`](./implementacion/CONFIG-SSM.md)).

![Instancias EC2 app y monitoreo](evidencias/capturas/27_ec2_instancias_app_monitoreo.jpg)

*Captura 27. Consola EC2: instancias `app` (`t3.medium`) y `monitoreo` (`t3.small`) en estado Running, 2/2 checks passed, zona `us-east-1b`.*

La evidencia de las instancias desplegadas está en la captura 27 (consola EC2). La definición reproducible está en [`terraform/`](./terraform/).

### 4.2 Métricas de infraestructura (AC-1)

**Exporter y agente.** `node_exporter` v1.8.2 corre como contenedor en la EC2 app y expone CPU, memoria, disco y red en `:9100` ([`docker-compose.node-exporter.yml`](./observabilidad/docker-compose.node-exporter.yml)). Las seis plataformas y HAProxy exponen sus propias métricas en `/metrics`.

**Prometheus** ([`prometheus.yml.tpl`](./observabilidad/prometheus/prometheus.yml.tpl), comentado línea por línea):

| Parámetro | Valor | Razón |
|---|---|---|
| `scrape_interval` | 15 s | Permite ver con ~12 muestras la falla más corta de la simulación (3 min a ×12) |
| Retención | 7 días y 2 GB | Cubre el análisis posterior sin inflar el disco |
| Jobs | `prometheus`, `andys-plataformas` (6 targets), `haproxy`, `node` | 9 targets en total |
| Etiquetas | `plataforma`, `rol`, `entorno`, `proyecto` | Segmentan los paneles y el costo |
| Alertas | Ninguna en Prometheus | Las alarmas operativas viven en CloudWatch |

![Targets de Prometheus 9/9 UP](evidencias/capturas/28_prometheus_targets_9_up.png)

*Captura 28. Página `/targets` de Prometheus: **9/9 UP** — `andys-plataformas` 6/6 (gateway, web, stock, agenda, crm, pagos), `haproxy` 1/1, `node` 1/1 y `prometheus` 1/1.*

**Consultas PromQL** (fuente: [`docs/consultas-promql.md`](./docs/consultas-promql.md)). Las tres primeras identifican fallas de infraestructura; las demás aíslan la causa:

| N.º | Consulta | Falla que aísla |
|---|---|---|
| 1 | `sum by (servicio) (rate(http_requests_total[1m]))` | Caída o salto de tráfico por servicio (campaña) |
| 2 | `sum by (servicio) (rate(http_requests_total{status_code=~"5.."}[2m]))` | Errores 5xx por servicio (SLO de disponibilidad) |
| 3 | `histogram_quantile(0.95, sum by (le, servicio) (rate(http_request_duration_seconds_bucket[2m])))` | Latencia p95 por servicio (SLO ≤ 2 s) |
| 4 | `histogram_quantile(0.95, sum by (le, servicio, destino) (rate(dependencia_request_duration_seconds_bucket[2m])))` | Lentitud del proveedor externo (`gateway_lento`) |
| 5 | `100 - avg(rate(node_cpu_seconds_total{mode="idle"}[1m])) * 100` | CPU del host: descarta la carga como causa |
| 6 | `100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)` | Memoria del host |

Las consultas 3 y 4 se optimizan con `sum by (le, ...)` antes de `histogram_quantile`, para agregar los *buckets* por las etiquetas útiles y no calcular el percentil por cada serie.

**Evidencia de las consultas** (pestaña Graph de Prometheus, lab en `18.207.125.132:9090`):

| Consulta | Captura | Resultado |
|---|---|---|
| 1. Requests por servicio | [29](evidencias/capturas/29_promql_requests.jpg) | 6 series con tasa > 0 |
| 2. Errores 5xx por servicio | [30](evidencias/capturas/30_promql_5xx.jpg) | 6 series |
| 3. Latencia p95 por servicio | [31](evidencias/capturas/31_promql_latencia_p95.jpg) | 6 series ~4,7–4,9 ms |
| 4. Latencia p95 por dependencia | [32](evidencias/capturas/32_promql_dependencia_gateway.jpg) | Serie `{destino="stock-api", servicio="web"}`; valor `NaN` en la ventana de 2 min (sin muestras suficientes en ese instante) |
| 5. CPU del host | [46](evidencias/capturas/46_promql_cpu_host.jpg) | 5,17 % (editor Grafana) |
| 6. Memoria del host | [47](evidencias/capturas/47_promql_ram_host.jpg) | 25,5 % (editor Grafana) |

![Consulta 1: requests](evidencias/capturas/29_promql_requests.jpg)

*Captura 29. `sum by (servicio) (rate(http_requests_total[1m]))`.*

![Consulta 2: 5xx](evidencias/capturas/30_promql_5xx.jpg)

*Captura 30. `sum by (servicio) (rate(http_requests_total{status_code=~"5.."}[2m]))`.*

![Consulta 3: latencia p95](evidencias/capturas/31_promql_latencia_p95.jpg)

*Captura 31. `histogram_quantile(0.95, sum by (le, servicio) (rate(http_request_duration_seconds_bucket[2m])))`.*

![Consulta 4: dependencia](evidencias/capturas/32_promql_dependencia_gateway.jpg)

*Captura 32. `histogram_quantile(0.95, sum by (le, servicio, destino) (rate(dependencia_request_duration_seconds_bucket[2m])))`.*

Durante el incidente, el panel de Grafana también muestra latencia servicios vs dependencias: [31 panel](evidencias/capturas/31_promql_latencia_p95_panel.jpg).

**Lo que mostró la corrida.** En el dashboard de Infraestructura la CPU del host se mantuvo entre 6 % y 16 % y la RAM entre 25 % y 27 %, mientras el negocio estaba en 0 %. Es exactamente la "ceguera" del post-mortem: **la infraestructura estaba sana y el servicio roto.** La latencia y el tráfico sí reflejaron `db_lenta` y la campaña (captura 10; recuperación en la 19).

### 4.3 Instrumentación y logs (AC-4)

**Captura de logs.** El CloudWatch Agent ([`amazon-cloudwatch-agent.json`](./observabilidad/cloudwatch/agent/amazon-cloudwatch-agent.json)) envía los seis archivos `/var/log/andysmotors/*.log` al grupo `/andysmotors/plataformas`, un *stream* por plataforma, con **retención de 14 días** (nunca "no expira", por costo).

**Instrumentación para métricas de negocio.** Las aplicaciones registran eventos JSON con `request_id`, sucursal y escenario. Cinco **filtros métricos** ([`terraform/cloudwatch.tf`](./terraform/cloudwatch.tf)) convierten esos eventos en métricas personalizadas del espacio de nombres `AndysMotors/Negocio`:

| Métrica | Patrón del log | Falla que representa |
|---|---|---|
| `AgendamientosDescartados` | `mensaje = "agendamiento descartado sin persistir"` | `agenda_silenciosa` |
| `OportunidadesSinCliente` | `mensaje = "oportunidad creada sin cliente asociado"` | `crm_huerfano` |
| `PagosLentos` | servicio pagos, `duracion_ms > 2000` | `gateway_lento`, `db_lenta` |
| `PagosRechazados` | servicio pagos, `status = 402` | `gateway_rechazos` |
| `ErroresAplicacion` | `nivel = "error"` | Errores generales |

Todas usan `default_value = 0` para mantener la serie continua entre eventos.

**Dashboard unificado de CloudWatch** ([`incidente-unificado.json.tftpl`](./observabilidad/cloudwatch/dashboards/incidente-unificado.json.tftpl)): estado de las 4 alarmas, eventos de falla acumulados, evolución temporal por falla y una tabla de trazabilidad de logs `warn/error`.

![CloudWatch con las 4 alarmas en ALARM](evidencias/capturas/16_durante_cloudwatch_4_alarmas_en_alarm.jpg)

*Captura 16. Durante — CloudWatch: las 4 alarmas en ALARM (327 / 131 / 220 / 19 eventos). 14:37:41 hora real (incidente 12:56).*

![CloudWatch unificado tras la corrida](evidencias/capturas/50_despues_cloudwatch_dashboard_totales.jpg)

*Captura 50. Dashboard unificado una vez terminada la simulación: las 4 alarmas en OK y los totales de eventos de falla (317 agenda, 541 CRM, 211 pagos lentos, 129 pagos rechazados) que muestra el widget. Difieren de los 327 / 131 / 220 / 19 de la captura 16 porque corresponden a otro rango de tiempo.*

![CloudWatch Logs Insights](evidencias/capturas/33_logs_insights_warn_error.jpg)

*Captura 33. Logs Insights sobre `/andysmotors/plataformas`: consulta de trazabilidad `warn`/`error` con 7.189 coincidencias; aparecen `db_lenta`, `crm_huerfano`, `agenda_silenciosa` y un error de pool de conexiones. Ventana de 3 h (incluye la corrida).*

![Métricas personalizadas AndysMotors/Negocio](evidencias/capturas/34_metricas_personalizadas_andysmotors_negocio.jpg)

*Captura 34. Widget del dashboard con las 4 métricas del namespace `AndysMotors/Negocio` (Agenda Silenciosa, CRM Huérfano, Pagos Lentos, Pagos Rechazados), estadística Sum y período de 5 min.*

![Log groups: retención y filtros](evidencias/capturas/51_log_groups_retencion_filtros.jpg)

*Captura 51. Log group `/andysmotors/plataformas`: retención de 2 semanas y 5 metric filters.*

Otras consultas de Insights (por ejemplo, agregación por sucursal) están documentadas en [`docs/consultas-insights.md`](./docs/consultas-insights.md).

### 4.4 Alarmas y notificaciones (AC-5)

Cuatro alarmas operativas ligadas a las métricas personalizadas, definidas en [`terraform/cloudwatch.tf`](./terraform/cloudwatch.tf). Todas notifican al tema SNS `andysmotors-alertas` al entrar en ALARM y al volver a OK.

| Alarma | Métrica | Umbral | Fundamento del umbral |
|---|---|---|---|
| `Agenda-Silenciosa` | `AgendamientosDescartados` (suma) | ≥ 1 en 1 min | SLO de éxito de Agenda ≥ 99 %. En operación normal vale 0, así que cualquier descarte consume presupuesto de error |
| `CRM-Oportunidades-Huerfanas` | `OportunidadesSinCliente` | ≥ 1 en 1 min | Normal = 0; cada oportunidad huérfana vale CLP 186.480 |
| `Pagos-Latencia` | `PagosLentos` | ≥ 5 en 5 min | SLO de latencia p95 ≤ 2 s; se tolera ruido aislado pero no una tendencia |
| `Pagos-Rechazos` | `PagosRechazados` | ≥ 10 en 5 min | Tasa normal de rechazo 4 %; el umbral es ~2,5 veces la línea base |

El período de 1 minuto en Agenda y CRM responde al hallazgo central del post-mortem: la meta es detectar en **minutos**, no en horas.

**Trazabilidad medida en la corrida** (falla → métrica → alarma → correo SNS):

| Alarma | Falla activada | Correo SNS recibido (hora local) | Demora | Captura |
|---|---|---|---|---|
| Agenda-Silenciosa | 14:23:58 | 14:25:53 | **1 min 55 s** | [08](evidencias/capturas/08_durante_cloudwatch_28_eventos_agenda.jpg), [09](evidencias/capturas/09_durante_email_sns_alarma_agenda_silenciosa.jpg) |
| Pagos-Latencia | 14:31:18 | 14:32:28 | **1 min 10 s** | [12](evidencias/capturas/12_durante_cloudwatch_ficha_alarma_pagos_latencia.jpg), [13](evidencias/capturas/13_durante_email_sns_alarma_pagos_latencia.jpg) |
| Pagos-Rechazos | 14:35:27 | 14:31:44 | Se activó **antes** de la falla (ver nota) | [11](evidencias/capturas/11_durante_email_sns_alarma_pagos_rechazos.jpg) |
| CRM-Oportunidades-Huerfanas | 14:33:47 | 14:47:53 (OK) | Recuperación a OK documentada por correo SNS | [16](evidencias/capturas/16_durante_cloudwatch_4_alarmas_en_alarm.jpg), [35](evidencias/capturas/35_email_sns_ok_crm_oportunidades_huerfanas.png) |
| Recuperación (OK) Agenda-Silenciosa | rollback 14:47:07 | 14:49:53 | 2 min 46 s | [24](evidencias/capturas/24_despues_email_sns_ok_agenda_silenciosa.jpg), [25](evidencias/capturas/25_despues_cloudwatch_4_alarmas_ok.jpg) |

Frente a los **3 h 08 min** del incidente real, la alarma de Agenda detectó la falla en menos de dos minutos (reducción del 99 %). Estos tiempos son reales y no dependen de la aceleración del reloj de la simulación.

![Correo SNS de la alarma Agenda-Silenciosa](evidencias/capturas/09_durante_email_sns_alarma_agenda_silenciosa.jpg)

*Captura 09. Durante — Notificación SNS: ALARM Agenda-Silenciosa (17:25:53 UTC). 14:26:30 hora real (incidente 10:42).*

> **Nota sobre `Pagos-Rechazos` (hallazgo de calibración).** La alarma se activó a las 14:31:44 con 11 rechazos en 5 minutos (umbral ≥ 10), cuando el tráfico de la campaña ya estaba activo y antes de activar `gateway_rechazos` (14:35:27). El umbral absoluto queda cerca del nivel normal (4 % de rechazo) cuando el volumen sube. **Mejora propuesta:** usar una alarma sobre la *tasa* (rechazados / total) con un umbral de 10 %, o un umbral absoluto proporcional al tráfico.

![Suscripción SNS confirmada](evidencias/capturas/37_sns_suscripcion_confirmada.png)

*Captura 37. Confirmación de la suscripción al tema SNS `andysmotors-alertas` (cuenta `613895857683`). Subscription ID: `arn:aws:sns:us-east-1:613895857683:andysmotors-alertas:2059a44a-86c1-48a8-ab15-f4c0bb6739df`.*

La suscripción SNS quedó confirmada (captura 37). Se evidencian correos de Agenda-Silenciosa, Pagos-Latencia, Pagos-Rechazos, la recuperación a OK de Agenda y el correo de **CRM-Oportunidades-Huérfanas** al volver a OK (captura 35). El estado ALARM de CRM durante el incidente aparece en el dashboard unificado (captura 16). La configuración de las alarmas está en [`terraform/cloudwatch.tf`](./terraform/cloudwatch.tf) y en la ficha de Pagos-Latencia (captura 12).

![Correo SNS OK CRM-Oportunidades-Huérfanas](evidencias/capturas/35_email_sns_ok_crm_oportunidades_huerfanas.png)

*Captura 35. Notificación SNS: `AndysMotors-CRM-Oportunidades-Huerfanas` pasa de ALARM a OK (11-dic-2026 17:47:53 UTC).*

### 4.5 Dashboards (AC-1, AC-2, AC-3)

Archivos en [`observabilidad/grafana/dashboards-corregidos/`](./observabilidad/grafana/dashboards-corregidos/). Los tres usan el datasource `Prometheus`, actualización cada 5 s y ventana de 15 minutos.

**Cumplimiento de los requisitos mínimos:**

| Requisito | Infraestructura | Negocio | Costos y Pérdidas |
|---|---|---|---|
| Al menos 3 paneles con distintos tipos | 7 paneles: 2 gauges, 1 stat y 4 series de tiempo | 3 paneles: gauge, stat, serie de tiempo | 6 paneles: 4 stat, 1 bar gauge y 1 serie de tiempo |
| Lenguaje | Técnico (p95, 5xx, req/s) | Ejecutivo (efectividad, integridad) | Ejecutivo (CLP, pérdida, costo) |
| Gráficos autoexplicativos | Títulos, unidades y ejes rotulados | Ídem | Ídem |
| Semaforización por SLO | Ver tabla | Ver tabla | Ver tabla |

**Semaforización** (umbrales con color dinámico):

| Dashboard | Panel | Verde | Amarillo | Rojo | Origen |
|---|---|---|---|---|---|
| Infraestructura | Latencia p95 (s) | ≤ 2 | 2 a 3 | > 3 | SLO ≤ 2 s, SLA ≤ 3 s |
| Infraestructura | Errores 5xx (%) | ≤ 0,5 | 0,5 a 1 | > 1 | Disponibilidad SLO 99,5 %, SLA 99 % |
| Infraestructura | CPU host (%) | < 70 | 70 a 80 | ≥ 80 | Umbral operativo estándar |
| Infraestructura | RAM (%) | < 75 | 75 a 90 | ≥ 90 | Umbral operativo estándar |
| Negocio | Efectividad de agendamiento (%) | ≥ 99 | 98 a 99 | < 98 | SLO ≥ 99 %, SLA ≥ 98 % |
| Negocio | Oportunidades vinculadas (%) | ≥ 99 | 98 a 99 | < 98 | Mismo criterio que Agenda |
| Negocio | Aprobación de pagos (%) | ≥ 90 | 80 a 90 | < 80 | Tasa normal de aprobación ≈ 96 % |
| Costos | Pérdida estimada 15 min (CLP) | 0 | > 0 | ≥ 1.500.000 | Rojo = pérdida significativa para la gerencia |
| Costos | Ritmo de pérdida (CLP/min) | 0 | > 0 | ≥ 500.000 | Cercano al ritmo del incidente real (≈ 557.000 CLP/min) |

**Expresiones principales** (con `or vector(0)` y denominadores `> 0` para mostrar 0 o "Sin tráfico" y no un falso 0 %):

```promql
# Efectividad de agendamiento (%): confirmados / solicitados
100 * (sum(rate(agendamientos_confirmados_total[2m])) or vector(0))
    / (sum(rate(agendamientos_solicitados_total[2m])) > 0)

# Pérdida estimada en 15 min (CLP): agenda + CRM + pagos, con los parámetros del post-mortem 4.2
  clamp_min(sum(increase(agendamientos_solicitados_total[15m])) - sum(increase(agendamientos_confirmados_total[15m])), 0) * 279720
+ clamp_min(sum(increase(oportunidades_creadas_total[15m])) - sum(increase(oportunidades_vinculadas_total[15m])), 0) * 186480
+ clamp_min(sum(increase(pagos_total{resultado!="aprobado"}[15m])) - 0.04 * sum(increase(pagos_total[15m])), 0) * 0.22 * 1132200
```

El dashboard de Costos también muestra, como **referencia fija y no como métrica**, la pérdida real del post-mortem (CLP 154.843.440), el costo mensual de la observabilidad (CLP 157.681) y la relación anual (1,22 %).

![Dashboard de Negocio durante la falla](evidencias/capturas/17_durante_negocio_pico_incidente_0pct_0pct.jpg)

*Captura 17. Durante — Negocio: pico del incidente, agendamiento 0% y CRM 0%. 14:38:41 hora real (incidente 13:08).*
![Dashboard de Costos](evidencias/capturas/15_durante_costos_270M.jpg)

*Captura 15. Durante — Costos: pérdida acumulada CLP 270 M con desglose por causa. 14:36:21 hora real (incidente 12:40).*

![Umbrales Grafana Negocio](evidencias/capturas/39_umbrales_grafana_negocio.jpg)

*Captura 39. Panel Efectividad de Agendamiento: umbrales absolutos verde ≥ 99 %, amarillo ≥ 95 %, rojo por debajo (alineados al SLO ≥ 99 %).*

![Umbrales Grafana Infraestructura (CPU)](evidencias/capturas/38_umbrales_grafana_infra_cpu.jpg)

*Captura 38. Panel Uso de CPU Host: umbrales absolutos amarillo ≥ 70 %, rojo ≥ 80 %.*

Hay una captura adicional del panel Uso de Disco con umbrales 70 / 85 ([52](evidencias/capturas/52_umbrales_grafana_infra_disco.jpg)).

![Umbrales Grafana Costos](evidencias/capturas/40_umbrales_grafana_costos.jpg)

*Captura 40. Panel Desglose de Pérdida por Falla: umbrales absolutos base verde, amarillo ≥ 1, rojo ≥ 1.000.000 CLP.*

### 4.6 Estrategia FinOps (AC-6, AC-7)

#### Etiquetado (tags)

Taxonomía definida en [`docs/taxonomia-etiquetas.md`](./docs/taxonomia-etiquetas.md) (claves en `PascalCase`, valores en `kebab-case`, sin espacios ni acentos). Se aplica con `default_tags` del proveedor AWS en Terraform, por lo que **todo recurso creado hereda las etiquetas**:

| Clave | Valor | Para qué sirve |
|---|---|---|
| `Entorno` | `lab` | Separa el gasto del laboratorio del de producción |
| `Responsable` | `sre-observabilidad` | Equipo que responde por el gasto |
| `CentroDeCostos` | `cc-observabilidad` | Imputación contable |
| `Proyecto` | `andysmotors-eft` | Iniciativa que origina el costo |
| `Plataforma` | `transversal` | Sistema de negocio al que se atribuye |

Cada EC2 agrega además `Name` y `Rol` (`app`, `monitoreo`). Con esto, el costo de observar se puede filtrar por `Proyecto` y por `CentroDeCostos` en Cost Explorer.

![Tags de la EC2 app](evidencias/capturas/41_tags_ec2_app.png)

*Captura 41. Pestaña Tags de la instancia `app` (`i-0a3f644d5510fbc8e`, cuenta `613895857683`): `Proyecto=andysmotors-eft`, `Entorno=lab`, `CentroDeCostos=cc-observabilidad`, `Responsable=sre-observabilidad`, `Plataforma=transversal`, `Rol=app`.*

![Tags de la EC2 monitoreo](evidencias/capturas/42_tags_ec2_monitoreo.png)

*Captura 42. Pestaña Tags de la instancia `monitoreo` (`i-0e8c217ece41c28c2`, cuenta `613895857683`): misma taxonomía FinOps con `Rol=monitoreo`.*

![Cost Explorer por servicio](evidencias/capturas/53_cost_explorer_servicios.png)

*Captura 53. Cost Explorer disponible en la cuenta de alumno (`613895857683`): últimos 6 meses agrupados por *Service*. El agrupado por tag `Proyecto` depende de activar la asignación de costos por etiqueta en Billing.*

La taxonomía está aplicada por Terraform a ambos roles EC2 y al log group ([`docs/taxonomia-etiquetas.md`](./docs/taxonomia-etiquetas.md)), con evidencia visual en las capturas 41 y 42.

#### Proyección financiera

Detalle de cálculo en [`docs/proyeccion-financiera.md`](./docs/proyeccion-financiera.md). Totales oficiales de AWS Pricing Calculator (us-east-1, 27-nov-2026):

| Escenario | Diseño | USD/mes | USD/12 meses |
|---|---|---|---|
| A | Propuesta inicial: 600 series, 10 s, DEBUG sin expiración, 8 dashboards | 2.435,28 | 29.223,36 |
| **B (adoptado)** | 50 series, 60 s, INFO con 14 días, 3 dashboards, 14 alarmas | **165,98** | **1.991,76** |
| Ahorro de B frente a A | | 2.269,30 (93,2 %) | ≈ 27.232 |

El stack de este informe (3 dashboards, 4 alarmas de negocio, retención de 14 días) corresponde al **Escenario B**. A 950 CLP/USD:

| Concepto | CLP |
|---|---|
| Costo mensual de observar (B) | 157.681 |
| Costo anual de observar (B) | 1.892.172 |
| Pérdida directa del incidente (post-mortem 4.3) | 154.843.440 |
| **Costo anual de observar / pérdida de un solo incidente** | **1,22 %** |
| Pérdida del incidente / costo anual de observar | ≈ 82 veces |

**Punto de equilibrio.** Un agendamiento perdido vale CLP 279.720. Evitar la pérdida de **un solo agendamiento al mes** (157.681 < 279.720) ya paga el costo mensual, y siete agendamientos (1.892.172 ÷ 279.720 = 6,8) pagan el año completo. El incidente perdió 486.

**Pérdida evitable según la detección.** La pérdida del incidente es proporcional al tiempo que la falla queda sin atender. Con una alarma que detecta en ~2 minutos y una mitigación en el tiempo de reacción que ya mostró el equipo (MTTA de 15 min), la exposición baja de 278 minutos a unos 17:

| Supuesto de reducción de la exposición | Pérdida evitada (CLP) | Pérdida evitada / costo anual de observar |
|---|---|---|
| 50 % (conservador) | 77.421.720 | ≈ 41 veces |
| 75 % | 116.132.580 | ≈ 61 veces |
| 94 % (detección en 2 min y mitigación en 15 min) | ≈ 145.552.000 | ≈ 77 veces |

> **Aviso.** Estos porcentajes son supuestos para el análisis de sensibilidad, no mediciones. El cálculo asume que la pérdida crece linealmente con el tiempo de exposición.

Los exports del AWS Pricing Calculator (escenarios A y B) están en [`docs/pricing-ep4/`](./docs/pricing-ep4/). La proyección costo-beneficio está en esta sección y en [`docs/proyeccion-financiera.md`](./docs/proyeccion-financiera.md). AWS Budgets no se configuró en esta corrida del Learner Lab; el control de costo se aborda con etiquetas FinOps, proyección y el dashboard de Costos.

### 4.7 Evidencias dinámicas

Los GIF se construyeron a partir de las grabaciones de pantalla de la corrida y avanzan un cuadro cada 1,8 s. Los cuadros están sin texto agregado; la fase, la hora real, la hora del incidente y el último evento de la bitácora de cada cuadro se detallan en la tabla bajo cada GIF. El índice completo está en [`evidencias/INDICE.md`](./evidencias/INDICE.md).

#### Negocio

![GIF Negocio](evidencias/gifs/gif_negocio_agendamiento_y_crm.gif)

Agendamiento 100 % → 94,9 % → 4 % → 0 %, CRM cae a 0 % y todo se recupera tras el rollback.

| Cuadro | Fase | Hora real | Hora del incidente | Último evento de la bitácora |
|---|---|---|---|---|
| 1 | ANTES | 14:19:02 | 09:13 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| 2 | DURANTE | 14:24:20 | 10:16 | 10:12 agenda_silenciosa ON |
| 3 | DURANTE | 14:25:00 | 10:24 | 10:12 agenda_silenciosa ON |
| 4 | DURANTE | 14:25:30 | 10:30 | 10:30 campaña: tráfico sube |
| 5 | DURANTE | 14:25:50 | 10:34 | 10:30 campaña: tráfico sube |
| 6 | DURANTE | 14:35:31 | 12:30 | 12:30 gateway_rechazos ON |
| 7 | DURANTE | 14:38:41 | 13:08 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| 8 | DESPUÉS | 14:47:23 | 14:53 | 14:50 agenda_silenciosa OFF |
| 9 | DESPUÉS | 14:49:03 | 15:13 | 15:10 Cierre del incidente |
| 10 | DESPUÉS | 14:49:23 | 15:17 | 15:10 Cierre del incidente |

#### Infraestructura

![GIF Infraestructura](evidencias/gifs/gif_infraestructura_latencia_y_recuperacion.gif)

CPU y RAM bajas, mientras suben la latencia y el tráfico; se normalizan tras apagar las fallas.

| Cuadro | Fase | Hora real | Hora del incidente | Último evento de la bitácora |
|---|---|---|---|---|
| 1 | ANTES | 14:19:12 | 09:15 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| 2 | DURANTE | 14:29:40 | 11:20 | 11:05 db_lenta ON |
| 3 | DURANTE | 14:33:41 | 12:08 | 11:40 gateway_lento ON |
| 4 | DURANTE | 14:35:41 | 12:32 | 12:30 gateway_rechazos ON |
| 5 | DURANTE | 14:38:31 | 13:06 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| 6 | DURANTE | 14:40:41 | 13:32 | 13:20 DETECCIÓN: la sucursal Maipú reporta clientes sin agenda |
| 7 | DESPUÉS | 14:45:53 | 14:35 | 14:35 crm_huerfano OFF |

#### Costos y Pérdidas

![GIF Costos y Pérdidas](evidencias/gifs/gif_costos_perdida_acumulada.gif)

La pérdida acumulada sube de 0 a CLP 410 M en pantalla durante la simulación.

| Cuadro | Fase | Hora real | Hora del incidente | Último evento de la bitácora |
|---|---|---|---|---|
| 1 | ANTES | 14:19:22 | 09:17 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| 2 | DURANTE | 14:24:50 | 10:22 | 10:12 agenda_silenciosa ON |
| 3 | DURANTE | 14:26:50 | 10:46 | 10:30 campaña: tráfico sube |
| 4 | DURANTE | 14:28:40 | 11:08 | 11:05 db_lenta ON |
| 5 | DURANTE | 14:30:10 | 11:26 | 11:05 db_lenta ON |
| 6 | DURANTE | 14:33:51 | 12:10 | 12:10 crm_huerfano ON |
| 7 | DURANTE | 14:36:21 | 12:40 | 12:30 gateway_rechazos ON |
| 8 | DURANTE | 14:38:21 | 13:04 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| 9 | DURANTE | 14:39:41 | 13:20 | 13:20 DETECCIÓN: la sucursal Maipú reporta clientes sin agenda |
| 10 | DESPUÉS | 14:48:33 | 15:07 | 14:50 agenda_silenciosa OFF |

#### CloudWatch

![GIF CloudWatch](evidencias/gifs/gif_cloudwatch_trazabilidad_alarmas.gif)

0 eventos → 28 → 327 / 131 / 220 / 19; 4 alarmas en ALARM y luego en OK.

| Cuadro | Fase | Hora real | Hora del incidente | Último evento de la bitácora |
|---|---|---|---|---|
| 1 | ANTES | 14:20:02 | 09:25 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| 2 | DURANTE | 14:26:20 | 10:40 | 10:30 campaña: tráfico sube |
| 3 | DURANTE | 14:34:51 | 12:22 | 12:10 crm_huerfano ON |
| 4 | DURANTE | 14:37:41 | 12:56 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| 5 | DESPUÉS | 14:49:53 | 15:23 | 15:10 Cierre del incidente |
| 6 | DESPUÉS | 14:50:53 | 15:35 | 15:10 Cierre del incidente |

#### Capturas por fase

Las capturas están en [`evidencias/capturas/`](./evidencias/capturas/), sin texto agregado. Las 01 a 25 provienen de la corrida y llevan hora de la bitácora; las 28 a 50 (tabla siguiente) provienen de una grabación posterior. Descripción de las 01 a 25:

| N.º | Fase | Qué muestra | Hora real | Hora del incidente | Último evento |
|---|---|---|---|---|---|
| [01](evidencias/capturas/01_antes_negocio_agendamiento_100pct.jpg) | ANTES | Grafana Negocio: agendamiento 100% y oportunidades vinculadas 100% | 14:19:02 | 09:13 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [02](evidencias/capturas/02_antes_infraestructura_cpu_ram_normal.jpg) | ANTES | Grafana Infraestructura: CPU y RAM normales, sin 5xx | 14:19:12 | 09:15 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [03](evidencias/capturas/03_antes_costos_perdida_cero.jpg) | ANTES | Grafana Costos: pérdida acumulada en 0 CLP | 14:19:22 | 09:17 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [04](evidencias/capturas/04_antes_cloudwatch_sin_fallas.jpg) | ANTES | CloudWatch unificado: 0 eventos de falla | 14:20:02 | 09:25 | 09:00 Abren las sucursales. Comienza la Feria de Usados Certificados |
| [05](evidencias/capturas/05_durante_negocio_agenda_949pct_inicio_falla.jpg) | DURANTE | Negocio: agendamiento cae a 94,9% al activarse agenda_silenciosa | 14:24:20 | 10:16 | 10:12 agenda_silenciosa ON |
| [06](evidencias/capturas/06_durante_negocio_agenda_4pct.jpg) | DURANTE | Negocio: agendamiento cae a 4% (responde 201 sin guardar) | 14:25:50 | 10:34 | 10:30 campaña: tráfico sube |
| [07](evidencias/capturas/07_durante_costos_inicio_perdida.jpg) | DURANTE | Costos: la pérdida acumulada empieza a subir (CLP 3,98 M) | 14:24:50 | 10:22 | 10:12 agenda_silenciosa ON |
| [08](evidencias/capturas/08_durante_cloudwatch_28_eventos_agenda.jpg) | DURANTE | CloudWatch: 28 agendamientos descartados y alarma Agenda-Silenciosa en ALARM | 14:26:20 | 10:40 | 10:30 campaña: tráfico sube |
| [09](evidencias/capturas/09_durante_email_sns_alarma_agenda_silenciosa.jpg) | DURANTE | Notificación SNS: ALARM Agenda-Silenciosa (17:25:53 UTC) | 14:26:30 | 10:42 | 10:30 campaña: tráfico sube |
| [10](evidencias/capturas/10_durante_infra_db_lenta_latencia.jpg) | DURANTE | Infraestructura: latencia y tráfico con db_lenta + campaña activas | 14:29:40 | 11:20 | 11:05 db_lenta ON |
| [11](evidencias/capturas/11_durante_email_sns_alarma_pagos_rechazos.jpg) | DURANTE | Notificación SNS: ALARM Pagos-Rechazos (17:31:44 UTC) | 14:32:11 | 11:50 | 11:40 gateway_lento ON |
| [12](evidencias/capturas/12_durante_cloudwatch_ficha_alarma_pagos_latencia.jpg) | DURANTE | CloudWatch: ficha de la alarma Pagos-Latencia (umbral 5 por 5 min, SLO p95 <= 2 s); panel sin refrescar, aún muestra OK | 14:34:51 | 12:22 | 12:10 crm_huerfano ON |
| [13](evidencias/capturas/13_durante_email_sns_alarma_pagos_latencia.jpg) | DURANTE | Notificación SNS: ALARM Pagos-Latencia (17:32:28 UTC) | 14:35:01 | 12:24 | 12:10 crm_huerfano ON |
| [14](evidencias/capturas/14_durante_negocio_crm_huerfano_244pct.jpg) | DURANTE | Negocio: oportunidades vinculadas caen (crm_huerfano), agenda sigue en 0% | 14:35:31 | 12:30 | 12:30 gateway_rechazos ON |
| [15](evidencias/capturas/15_durante_costos_270M.jpg) | DURANTE | Costos: pérdida acumulada CLP 270 M con desglose por causa | 14:36:21 | 12:40 | 12:30 gateway_rechazos ON |
| [16](evidencias/capturas/16_durante_cloudwatch_4_alarmas_en_alarm.jpg) | DURANTE | CloudWatch: las 4 alarmas en ALARM (327 / 131 / 220 / 19 eventos) | 14:37:41 | 12:56 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| [17](evidencias/capturas/17_durante_negocio_pico_incidente_0pct_0pct.jpg) | DURANTE | Negocio: pico del incidente, agendamiento 0% y CRM 0% | 14:38:41 | 13:08 | 12:45 Las cajas reportan pagos lentos. Ticket P3 sin escalar |
| [18](evidencias/capturas/18_durante_costos_410M.jpg) | DURANTE | Costos: pérdida acumulada CLP 410 M (pico en pantalla de la simulacion) | 14:39:41 | 13:20 | 13:20 DETECCIÓN: la sucursal Maipú reporta clientes sin agenda |
| [19](evidencias/capturas/19_despues_infraestructura_recuperada.jpg) | DESPUÉS | Infraestructura: latencia y errores vuelven a la normalidad | 14:45:53 | 14:35 | 14:35 crm_huerfano OFF |
| [20](evidencias/capturas/20_despues_negocio_crm_recuperandose_585pct.jpg) | DESPUÉS | Negocio: CRM vinculando de nuevo (58,5%), agenda aún en 0% | 14:47:23 | 14:53 | 14:50 agenda_silenciosa OFF |
| [21](evidencias/capturas/21_despues_negocio_agenda_989pct.jpg) | DESPUÉS | Negocio: agendamiento se recupera tras el rollback (98,9%) | 14:49:03 | 15:13 | 15:10 Cierre del incidente |
| [22](evidencias/capturas/22_despues_negocio_100pct_recuperado.jpg) | DESPUÉS | Negocio: agendamiento 100% y CRM 100% | 14:49:23 | 15:17 | 15:10 Cierre del incidente |
| [23](evidencias/capturas/23_despues_cloudwatch_alarmas_aun_en_alarm.jpg) | DESPUÉS | CloudWatch: alarmas aún en ALARM hasta completar la ventana de evaluación | 14:49:53 | 15:23 | 15:10 Cierre del incidente |
| [24](evidencias/capturas/24_despues_email_sns_ok_agenda_silenciosa.jpg) | DESPUÉS | Notificación SNS: OK Agenda-Silenciosa (recuperación) | 14:50:13 | 15:27 | 15:10 Cierre del incidente |
| [25](evidencias/capturas/25_despues_cloudwatch_4_alarmas_ok.jpg) | DESPUÉS | CloudWatch: las 4 alarmas vuelven a OK, serie completa del incidente | 14:50:53 | 15:35 | 15:10 Cierre del incidente |

**Capturas adicionales** (grabación de las 15:17, con los dashboards ya terminada la simulación):

| N.º | Qué muestra |
|---|---|
| [28](evidencias/capturas/28_prometheus_targets_9_up.png) | Prometheus `/targets`: **9/9 UP** |
| [29](evidencias/capturas/29_promql_requests.jpg) | Consulta PromQL de requests por servicio en el editor de Grafana |
| [30](evidencias/capturas/30_promql_5xx.jpg) | Consulta PromQL de errores 5xx por servicio |
| [46](evidencias/capturas/46_promql_cpu_host.jpg) | Consulta PromQL de CPU del host (5,17 %) |
| [47](evidencias/capturas/47_promql_ram_host.jpg) | Consulta PromQL de RAM del host (25,5 %) |
| [48](evidencias/capturas/48_promql_costos_perdida_total.jpg) | Consulta de la pérdida total del dashboard de Costos (CLP 462.519.526 en la ventana de 15 min mostrada; difiere del CLP 410 M de la captura 18 porque es otra ventana) |
| [49](evidencias/capturas/49_promql_negocio_crm_vinculadas.jpg) | Consulta del panel de Integridad CRM (oportunidades vinculadas, 0 % en la ventana mostrada) |
| [50](evidencias/capturas/50_despues_cloudwatch_dashboard_totales.jpg) | Dashboard unificado de CloudWatch tras la corrida: 4 alarmas en OK y totales de 317 / 541 / 211 / 129 eventos |
| [27](evidencias/capturas/27_ec2_instancias_app_monitoreo.jpg) | EC2: `app` (t3.medium) y `monitoreo` (t3.small) Running |
| [31](evidencias/capturas/31_promql_latencia_p95_panel.jpg) | Panel latencia p95 servicios vs dependencias |
| [33](evidencias/capturas/33_logs_insights_warn_error.jpg) | Logs Insights: warn/error en `/andysmotors/plataformas` |
| [34](evidencias/capturas/34_metricas_personalizadas_andysmotors_negocio.jpg) | Métricas `AndysMotors/Negocio` en el widget del dashboard |
| [38](evidencias/capturas/38_umbrales_grafana_infra_cpu.jpg) | Umbrales CPU Host (70 / 80) |
| [39](evidencias/capturas/39_umbrales_grafana_negocio.jpg) | Umbrales Efectividad Agenda (95 / 99) |
| [51](evidencias/capturas/51_log_groups_retencion_filtros.jpg) | Log group: retención 2 semanas y 5 filtros métricos |
| [52](evidencias/capturas/52_umbrales_grafana_infra_disco.jpg) | Umbrales Uso de Disco (70 / 85) |
| [37](evidencias/capturas/37_sns_suscripcion_confirmada.png) | SNS: suscripción a `andysmotors-alertas` confirmada (cuenta alumno visible) |
| [41](evidencias/capturas/41_tags_ec2_app.png) | Tags FinOps de la EC2 `app` (cuenta alumno visible) |
| [42](evidencias/capturas/42_tags_ec2_monitoreo.png) | Tags FinOps de la EC2 `monitoreo` (cuenta alumno visible) |
| [35](evidencias/capturas/35_email_sns_ok_crm_oportunidades_huerfanas.png) | SNS OK: CRM-Oportunidades-Huérfanas |
| [53](evidencias/capturas/53_cost_explorer_servicios.png) | Cost Explorer agrupado por Service (cuenta alumno visible) |

Las evidencias dinámicas de la defensa son los cuatro GIF de [`evidencias/gifs/`](./evidencias/gifs/). Las grabaciones completas no se incluyen en el repositorio por tamaño.

---

## 5. Resultados de la simulación

### 5.1 Qué detectó cada herramienta

| Falla | Dashboard que la mostró | Alarma que la detectó | Evidencia |
|---|---|---|---|
| `agenda_silenciosa` | Negocio: agendamiento cae de 100 % a 94,9 % y luego a 4 % | `Agenda-Silenciosa` en 1 min 55 s | 05, 06, 08, 09 |
| `db_lenta` | Infraestructura: sube la latencia p95 en todas las plataformas | Indirecta (`Pagos-Latencia`) | 10 |
| `gateway_lento` | Infraestructura: latencia p95 de la dependencia | `Pagos-Latencia` en 1 min 10 s | 12, 13 |
| `crm_huerfano` | Negocio: oportunidades vinculadas caen a 24 % y luego a 0 % | `CRM-Oportunidades-Huerfanas` (ALARM + correo OK) | 14, 16, 35 |
| `gateway_rechazos` | Negocio: aprobación de pagos baja | `Pagos-Rechazos` (ver nota de calibración) | 11 |

### 5.2 Resumen cuantitativo

| Indicador | Incidente real | Simulación con la solución |
|---|---|---|
| Alertas automáticas | 0 | 4 alarmas con correo SNS |
| Tiempo hasta la primera alerta | 3 h 08 min | **1 min 55 s** |
| Agendamiento en el punto más bajo | 0 % | 0 % (visible en el dashboard en menos de 2 minutos desde la falla) |
| Eventos de falla en CloudWatch (ventana final de 15 min) | no medidos | 317 agendamientos descartados, 541 oportunidades sin cliente, 211 pagos lentos y 129 pagos rechazados |
| Costo mensual de observar | 0 (sin visibilidad) | CLP 157.681 (USD 165,98) |

### 5.3 Limitaciones declaradas

1. **Las cifras de pérdida de la simulación no son comparables con el post-mortem.** El dashboard llegó a mostrar CLP 410 M en una ventana de 15 minutos, frente a CLP 154,8 M de todo el incidente real. La simulación usa más tráfico, comprime el tiempo ×12 y no aplica el 44 % recuperado por recontacto. Se usa para demostrar la **detección**, no el monto.
2. **Calibración de `Pagos-Rechazos`:** ver nota de la sección 4.4.
3. **El panel de CloudWatch no se refrescó solo** en algunos tramos de la grabación (mostraba 28 / 0 / 0 / 4 mientras ya había más fallas). En una operación real se debe dejar el *auto refresh* en 1 minuto.
4. **La corrida analizada fue una sola.** Faltan repeticiones para medir la variabilidad del tiempo de detección.

---

## 6. Conclusiones

1. **El incidente era visible y no se miraba.** Las métricas `agendamientos_solicitados_total` y `agendamientos_confirmados_total` ya existían, y los logs registraban cada descarte. La mejora no fue instalar sensores nuevos, sino **recolectar, graficar y alertar** lo que la aplicación ya emitía.
2. **Las tres capas se complementan.** En la simulación, la CPU nunca pasó del 16 % mientras el agendamiento estaba en 0 %. Solo el dashboard de Negocio y la alarma basada en logs mostraron la falla; el de Infraestructura permitió **descartar la carga** como causa y ubicar la lentitud en la base de datos y en el proveedor de pagos.
3. **La detección bajó de horas a minutos.** La alarma de Agenda avisó en 1 min 55 s, frente a los 3 h 08 min del incidente real (MTTD), con notificación automática por correo a soporte. Eso habría limitado la exposición a una fracción de los 278 minutos de impacto.
4. **El costo se justifica de forma clara.** Observar cuesta CLP 1,9 M al año (USD 1.991,76), el 1,22 % de lo que costó un solo incidente. Evitar siete agendamientos perdidos al año paga la inversión completa.
5. **La solución tiene mejoras pendientes, identificadas con evidencia:** recalibrar `Pagos-Rechazos` como tasa y no como conteo, activar el refresco automático del dashboard de CloudWatch y repetir la prueba para medir la variabilidad.
6. **Impacto en el negocio.** La combinación de dashboards con lenguaje ejecutivo, pérdida en pesos por minuto y alarmas con notificación cambia la conversación: el ticket de pagos que se trató como P3 durante una hora habría aparecido como una pérdida creciente en pantalla, con una alarma asociada. Con una señal así, la escalada a Nivel 1 se habría hecho en minutos y no a las 13:35.

---

## 7. Anexos

### 7.1 Estructura del repositorio

```
caso/                    # entorno de demostración del docente, post-mortem y simulador (sin modificar)
terraform/               # infraestructura: 2 EC2, SGs, log group, filtros, alarmas, SNS, tags
observabilidad/          # configuración instrumentada: Prometheus, node_exporter, agente CW, dashboards
  grafana/dashboards-corregidos/    # JSON de los tres dashboards usados en la corrida
  cloudwatch/                       # agente y dashboard unificado
docs/                    # PromQL, Logs Insights, umbrales SLA/SLO, etiquetas, proyección financiera
implementacion/          # guía paso a paso por SSM
evidencias/              # bitácora, capturas, GIF e índice
README-LAB.md            # procedimiento de laboratorio
```

### 7.2 Cómo reproducir

Ver [`README-LAB.md`](./README-LAB.md): `terraform apply`, configuración por SSM, importación de los dashboards y ejecución de la simulación.

```bash
export ANDYS_ADMIN_TOKEN=andys-lab
python3 caso/eft/scripts/simular_incidente.py --velocidad 12 --generador <ruta>/generar_trafico.py
```

### 7.3 Lista de verificación de la pauta

| Requisito | Estado | Ubicación |
|---|---|---|
| Repositorio con configuración comentada | Cumple | `observabilidad/`, `terraform/` |
| README con la estructura exigida | Cumple | Este documento |
| Declaración de uso de IA | Cumple | Inicio |
| Prometheus: targets y orígenes de datos | Cumple (**9/9 UP**, captura 28) | 4.2 |
| Mínimo 3 consultas PromQL con evidencia visual | Cumple (consultas 1–4; capturas 29–32) | 4.2 |
| Dashboard unificado en CloudWatch | Cumple | 4.3 · capturas 04, 08, 16, 25, 33, 34, 50, 51 |
| Alarma y notificación SNS | Cumple (correos Agenda/Pagos/CRM + SNS confirmada) | 4.4 |
| Taxonomía FinOps con tags | Cumple (taxonomía TF + capturas 41 y 42) | 4.6 |
| Proyección financiera | Cumple | 4.6 · `docs/proyeccion-financiera.md` |
| Evidencias dinámicas (3 dashboards) | Cumple (4 GIF) | 4.7 |
| Archivos comentados | Cumple (Prometheus y Terraform; agent documentado en 4.3) | `observabilidad/` |
| Presentación oral | Material visual listo en `evidencias/gifs/`; PPT en `presentacion/` según defensa | Parte II (70 %) |
