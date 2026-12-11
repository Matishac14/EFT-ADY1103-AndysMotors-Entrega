# Dashboards — Grafana (×3) + CloudWatch (×1)

Guía paso a paso en la **UI**. No hay generador automático: armas los paneles a mano, verificas, y luego exportas JSON al repo.

**Antes de empezar**

| Recurso | Dónde |
|---------|--------|
| Grafana | `http://IP_PUBLICA_MON:3000` → `admin` / clave de `.env` |
| Prometheus (targets) | `http://IP_PUBLICA_MON:9090/targets` → ideal **9/9 UP** |
| CloudWatch | Consola AWS → región `us-east-1` |
| Log group | `/andysmotors/plataformas` |
| Namespace métricas | `AndysMotors/Negocio` |
| Consultas | `docs/consultas-promql.md`, `docs/consultas-insights.md` |
| Umbrales | `docs/umbrales-sla-slo.md` |
| Costos CLP | `docs/umbrales-sla-slo.md` § económica / `docs/proyeccion-financiera.md` |

Datasource Grafana: debe existir **Prometheus** (provisionado) apuntando a `http://localhost:9090`.  
Connections → Data sources → Prometheus → **Save & test** (verde).

---

# PARTE G — Grafana

Convención de nombres:

| Dashboard | Título en UI |
|-----------|----------------|
| 1 | `EFT · Infraestructura` |
| 2 | `EFT · Negocio` |
| 3 | `EFT · Costos y Pérdidas` |

## Cómo crear un panel (siempre igual)

1. Dashboards → **New** → **New dashboard** → **Add visualization**
2. Datasource: **Prometheus**
3. Pega la PromQL en **Query** (modo Code)
4. Visualization: Time series / Stat / Gauge según la tabla
5. Panel options → Title = nombre de la fila
6. En **Thresholds** (si aplica) usa los colores de `docs/umbrales-sla-slo.md`
7. **Apply** → repite para el siguiente panel
8. Arriba a la derecha: **Save dashboard** (Ctrl/Cmd+S) → pon el título

Tip Explore: menú izquierdo **Explore** → prueba la query → **Add to dashboard**.

---

## G1) Dashboard `EFT · Infraestructura`

Objetivo: ver host + RED técnico (falla de infraestructura).

### Paneles (fila por fila)

| # | Título | Tipo | PromQL | Thresholds |
|---|--------|------|--------|------------|
| 1 | CPU host (%) | Time series / Gauge | ver abajo | amarillo ≥ 70 · rojo ≥ 85 |
| 2 | Memoria usada (%) | Time series / Gauge | ver abajo | amarillo ≥ 75 · rojo ≥ 90 |
| 3 | Requests/s por servicio | Time series | ver abajo | — |
| 4 | Errores 5xx/s por servicio | Time series | ver abajo | — |
| 5 | Latencia p95 (s) por servicio | Time series | ver abajo | amarillo ≥ 2 · rojo ≥ 3 |
| 6 | Latencia dependencia p95 (gateway) | Time series | ver abajo | amarillo ≥ 2 · rojo ≥ 3 |

**Queries — copia una por panel:**

```promql
# 1) CPU host (%)
100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[1m])) * 100)
```

```promql
# 2) Memoria usada (%)
100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)
```

```promql
# 3) Requests/s por servicio
sum by (servicio) (rate(http_requests_total[1m]))
```

```promql
# 4) Errores HTTP 5xx/s por servicio
sum by (servicio) (rate(http_requests_total{status_code=~"5.."}[2m]))
```

```promql
# 5) Latencia p95 (segundos) por servicio
histogram_quantile(0.95, sum by (le, servicio) (rate(http_request_duration_seconds_bucket[2m])))
```

```promql
# 6) Dependencias (gateway_lento / destino externo)
histogram_quantile(0.95, sum by (le, servicio, destino) (rate(dependencia_request_duration_seconds_bucket[2m])))
```

**Thresholds panel 5 (ejemplo):**  
Panel → Thresholds → Absolute: `2` = yellow, `3` = red. Unidad: seconds (`Unit` → `seconds (s)`).

**Verificar G1**

```text
- Hay series por servicio (web, stock, agenda, crm, pagos, gateway)
- CPU/memoria no están vacíos (node_exporter UP en Prometheus)
- Al generar tráfico al sitio, requests/s sube
```

Guarda como **`EFT · Infraestructura`**.

---

## G2) Dashboard `EFT · Negocio`

Objetivo: el punto ciego del post-mortem (métricas de negocio, no solo 5xx).

| # | Título | Tipo | PromQL |
|---|--------|------|--------|
| 1 | Agendamientos solicitados/s | Time series / Stat | ver abajo |
| 2 | Agendamientos confirmados/s | Time series / Stat | ver abajo |
| 3 | Gap agenda (solicitados − confirmados) | Time series | ver abajo |
| 4 | Oportunidades creadas/s | Time series | ver abajo |
| 5 | Oportunidades vinculadas/s | Time series | ver abajo |
| 6 | Pagos por resultado | Time series | ver abajo |
| 7 | Ratio éxito agenda (confirmados/solicitados) | Stat / Gauge | ver abajo |

```promql
# 1
sum(rate(agendamientos_solicitados_total[2m]))
```

```promql
# 2
sum(rate(agendamientos_confirmados_total[2m]))
```

```promql
# 3 — gap (en agenda_silenciosa este valor crece)
sum(rate(agendamientos_solicitados_total[2m])) - sum(rate(agendamientos_confirmados_total[2m]))
```

```promql
# 4
sum(rate(oportunidades_creadas_total[2m]))
```

```promql
# 5
sum(rate(oportunidades_vinculadas_total[2m]))
```

```promql
# 6
sum by (resultado) (rate(pagos_total[2m]))
```

```promql
# 7 — ratio éxito agenda (SLO ≥ 0.99)
sum(rate(agendamientos_confirmados_total[2m]))
/
clamp_min(sum(rate(agendamientos_solicitados_total[2m])), 1e-9)
```

**Thresholds panel 7:** verde ≥ 0.99 · amarillo ≥ 0.98 · rojo &lt; 0.98  
(Unit → `percent (0.0-1.0)` o deja float).

**Verificar G2**

```text
- Con el demo en marcha hay tasa > 0 en solicitados/confirmados
- En Explore, las series existen (si no: espera scrape 15s o revisa /metrics de agenda)
```

Guarda como **`EFT · Negocio`**.

---

## G3) Dashboard `EFT · Costos y Pérdidas`

Objetivo: traducir eventos de negocio a **CLP** (sección 4.2 del caso).  
En Grafana se usa **Metric Math** sobre PromQL o un Stat con expresión.

Valores unitarios (fijos del caso):

| Evento | CLP |
|--------|-----|
| 1 agendamiento no guardado | 279.720 |
| 1 oportunidad sin cliente | 186.480 |
| 1 reserva no pagada (abandono extra) | 1.132.200 |

### Opción A — paneles Stat con expresión (recomendado en lab)

Grafana 11: Query A = PromQL de **conteo de eventos** (si el demo expone counters de falla) o usa el **gap** como proxy de agendamientos perdidos.

```promql
# A — proxy "agendamientos no confirmados" (tasa → integrar en panel o usar increase)
increase(agendamientos_solicitados_total[15m]) - increase(agendamientos_confirmados_total[15m])
```

Luego en panel **Stat** → Expression → tipo **Math**:

```text
$A * 279720
```

Título: `Pérdida estimada agenda (15m) CLP`.

Para CRM, si tienes counters de oportunidades sin vínculo, o usa:

```promql
increase(oportunidades_creadas_total[15m]) - increase(oportunidades_vinculadas_total[15m])
```

Math: `$A * 186480` → `Pérdida estimada CRM (15m) CLP`.

Panel texto (Markdown) con los parámetros:

```markdown
## Parámetros económicos (post-mortem)
- Agendamiento no guardado: **CLP 279.720**
- Oportunidad sin cliente: **CLP 186.480**
- Reserva no pagada (extra): **CLP 1.132.200**
- Impacto directo incidente: **CLP 154.843.440**
```

### Opción B — solo referencia + enlace a CloudWatch

Si las series de “descartados” no viven en Prometheus (viven en logs → CW), deja en este dashboard:

1. Panel texto con la tabla CLP  
2. Stat estático / annotation del impacto total  
3. Link a CloudWatch dashboard (métricas `AgendamientosDescartados`, etc.)

**Verificar G3:** los Stats muestran número en CLP (puede ser ~0 fuera del incidente).

Guarda como **`EFT · Costos y Pérdidas`**.

---

## G4) Exportar JSON al repo (después de armarlos)

En cada dashboard:

1. ⚙ **Settings** (o Share) → **JSON Model** / **Export** → Save to file  
2. En tu Mac, copia a:

| Archivo en repo | Dashboard |
|-----------------|-----------|
| `observabilidad/grafana/dashboards/infraestructura.json` | EFT · Infraestructura |
| `observabilidad/grafana/dashboards/negocio.json` | EFT · Negocio |
| `observabilidad/grafana/dashboards/costos.json` | EFT · Costos y Pérdidas |

En mon (SSM), si quieres que el provider los recargue:

```bash
# Copiar los JSON a /opt/monitoring/grafana/dashboards/ (vim o scp mental: pegar con sudo vim)
sudo ls -la /opt/monitoring/grafana/dashboards/
# Esperar ~30 s o:
cd /opt/monitoring
sudo docker compose --env-file /opt/monitoring/.env -f /opt/monitoring/docker-compose.yml restart grafana
```

---

# PARTE CW — CloudWatch Dashboard unificado

Nombre sugerido: **`AndysMotors-Incidente-Unificado`**.

Referencia de layout: `observabilidad/cloudwatch/dashboards/incidente-unificado.json.tftpl`  
(Namespace real: `AndysMotors/Negocio`, log group: `/andysmotors/plataformas`.)

## CW0) Datos previos (consola)

CloudWatch → **Alarms** → anota que existen:

- `AndysMotors-Agenda-Silenciosa`
- `AndysMotors-CRM-Oportunidades-Huerfanas`
- `AndysMotors-Pagos-Rechazos`
- `AndysMotors-Pagos-Latencia`

CloudWatch → **Log groups** → `/andysmotors/plataformas` con streams.

## CW1) Crear dashboard vacío

1. CloudWatch → **Dashboards** → **Create dashboard**
2. Nombre: `AndysMotors-Incidente-Unificado`
3. Empieza vacío (Cancel en el wizard de widget si aparece) → **Add widget**

## CW2) Widget alarmas

1. **Add widget** → **Alarm status**
2. Selecciona las 4 alarmas `AndysMotors-*`
3. Title: `Estado de las alarmas`
4. Tamaño sugerido: ancho 8, alto 4

## CW3) Widget números (single value)

1. **Add widget** → **Number**
2. Metrics → **All** → namespace **`AndysMotors/Negocio`**
3. Agrega (Sum, period 5 min):

| Métrica |
|---------|
| `AgendamientosDescartados` |
| `OportunidadesSinCliente` |
| `PagosRechazados` |
| `PagosLentos` |

4. Title: `Eventos de falla (suma cada 5 min)`  
5. Activa sparkline si está disponible

## CW4) Widget time series — fallas por minuto

1. **Add widget** → **Line**
2. Mismas 4 métricas, **Sum**, period **1 minute**
3. Title: `Fallas de negocio por minuto`
4. Annotation horizontal en `1` (umbral agenda/CRM)

## CW5) Widget Logs Insights — latencia p95

1. **Add widget** → **Logs table** / **Logs** (query)
2. Log group: **solo** `/andysmotors/plataformas`
3. Query:

```
fields @timestamp, servicio, duracion_ms
| filter mensaje = "peticion atendida"
| stats pct(duracion_ms, 95) as p95_ms by bin(1m), servicio
```

4. Visualization: **Line** si la consola lo permite  
5. Title: `Latencia p95 por plataforma desde los logs (ms)`

## CW6) Widget Logs — warn/error por mensaje

```
fields servicio, mensaje
| filter nivel = "warn" or nivel = "error"
| filter mensaje != "escenario de falla modificado"
| stats count(*) as eventos by servicio, mensaje
| sort eventos desc
```

Title: `Eventos warn/error por plataforma y mensaje` (Bar).

## CW7) Widget Logs — tabla últimos críticos

```
fields @timestamp, servicio, nivel, mensaje, sucursal, request_id
| filter nivel = "warn" or nivel = "error"
| sort @timestamp desc
| limit 25
```

Title: `Ultimos eventos criticos (con request_id)` (Table).

## CW8) Guardar

**Save dashboard**.

**Verificar CW (antes del incidente):** números en ~0, alarmas OK.  
**Verificar CW (durante simulación):** Agenda/CRM pasan a ALARM; widgets de Sum suben; tabla de logs se llena.

---

# Logs Insights sueltos (evidencia EP3/EP4)

CloudWatch → **Logs Insights** → log group `/andysmotors/plataformas`.  
**Rango absoluto** de la bitácora del escenario (no “Last 1 hour” genérico).

Consultas listas en `docs/consultas-insights.md`. Mínimo útil:

**1 — Críticos agenda**

```
fields @timestamp, servicio, nivel, mensaje, request_id, sucursal, cliente_nombre
| filter nivel = "warn" or nivel = "error"
| filter mensaje != "escenario de falla modificado"
| sort @timestamp desc
| limit 100
```

**2 — Latencia gateway/pagos**

```
fields @timestamp, servicio, duracion_ms
| filter ispresent(duracion_ms) and mensaje = "peticion atendida"
| filter servicio = "gateway" or servicio = "pagos"
| stats avg(duracion_ms) as latencia_prom_ms,
        pct(duracion_ms, 95) as latencia_p95_ms
        by bin(1m), servicio
| sort @timestamp asc
```

**3 — Descartados por sucursal**

```
fields @timestamp, sucursal, cliente_nombre, request_id
| filter mensaje = "agendamiento descartado sin persistir"
| stats count(*) as descartados,
        count_distinct(cliente_nombre) as clientes_afectados
        by sucursal
| sort descartados desc
```

---

# Checklist

| # | Entregable | Listo cuando… |
|---|------------|----------------|
| G1 | Grafana Infraestructura | 6 paneles con datos; CPU/RED visibles |
| G2 | Grafana Negocio | Gap agenda y pagos por resultado visibles |
| G3 | Grafana Costos | Stats CLP o texto + enlace CW |
| CW | Dashboard unificado | 4 alarmas + 4 métricas + 3 widgets de logs |
| Export | JSON en repo | `infraestructura.json`, `negocio.json`, `costos.json` |
| SNS | Confirmado | suscripción no `PendingConfirmation` |

Siguiente paso operativo: Parte D de `implementacion/CONFIG-SSM.md` (simular incidente) con dashboards abiertos en otra pantalla.
