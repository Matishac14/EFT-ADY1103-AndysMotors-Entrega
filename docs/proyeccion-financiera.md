# Referencia EP4 (precios y escenarios A/B)

Usar como base para la proyección EFT: costo anual de observar vs pérdidas CLP 154.843.440 del post-mortem.
Stack EFT ≈ Escenario B (3 dashboards Grafana + 1 CW, retención 14 d, alarmas de negocio).

---

# Inventario de costos y proyección A vs B — AndysMotors EP4

Precios de lista referenciales **us-east-1** (Amazon CloudWatch Pricing).  
La expresión de lab `(CallCount/1000)*0.01` sigue la pauta del instrumento EP4.

| Concepto | Precio lista usado |
|---|---|
| Métrica personalizada (serie única) | USD 0.30 / métrica-mes |
| PutMetricData (API) | USD 0.01 / 1.000 solicitudes |
| Ingesta de logs | USD 0.50 / GB |
| Almacenamiento de logs | USD 0.03 / GB-mes |
| Dashboard personalizado | USD 3.00 / dashboard-mes |
| Alarma resolución estándar | USD 0.10 / alarma-mes |
| Alarma alta resolución | USD 0.30 / alarma-mes |

Mes de 30 días. Sin aplicar Free Tier (proyección de producción).

---

## 1. Inventario lab actual (orden de magnitud — telemetría del caso)

Estimación conservadora del entorno Learner Lab (EP2/EP3 + script EP4):

| Componente | Cantidad | Cálculo | USD/mes |
|---|---|---|---|
| Series personalizadas (negocio + filtros métricos) | ~12 | 12 × 0.30 | 3.60 |
| PutMetricData (script 1 call/min × 3 métricas batch) | ~43.200 calls | 43.200/1000 × 0.01 | 0.43 |
| Logs `/andysmotors/plataformas` (≈0.2 GB/día lab) | ~6 GB | 6 × 0.50 | 3.00 |
| Retención logs (≈6 GB mes) | 6 GB | 6 × 0.03 | 0.18 |
| Dashboards | 2 | 2 × 3.00 | 6.00 |
| Alarmas estándar | 2 | 2 × 0.10 | 0.20 |
| **Total lab (aprox.)** | | | **≈ 13.41** |

> En Learner Lab Billing/Cost Explorer no están disponibles: el costo observado se evidencia con `AWS/Usage` + Metric Math.

---

## 2. Escenario A — Diseño propuesto por desarrollo (producción)

Parámetros del instrumento:

| Parámetro | Valor A |
|---|---|
| Instancias EC2 | 30 |
| Métricas/instancia | 20 con dimensión `InstanceId` |
| Series totales | 30 × 20 = **600** |
| Envío | cada 10 s, **1 métrica por PutMetricData** |
| Logs | 1,5 GB/instancia/día · DEBUG · nunca expira |
| Dashboards | 8 |
| Alarmas | 25 estándar + 5 alta resolución |

### Cálculos A

**Métricas:** `600 × 0.30 = USD 180.00`

**API PutMetricData:**  
Calls/mes = `600 series × (86.400 s/día ÷ 10) × 30 días` = `600 × 8.640 × 30` = **155.520.000**  
Costo API = `155.520.000 / 1.000 × 0.01` = **USD 1.555,20**

**Logs ingesta:** `1,5 GB × 30 inst × 30 días` = **1.350 GB** → `1.350 × 0.50` = **USD 675,00**

**Logs almacenamiento (mes 1, sin caducidad; mes a mes crece):** ≈ 1.350 GB → `1.350 × 0.03` = **USD 40,50**  
*(A 12 meses sin retención el storage se acumula ≈ ×12 → riesgo financiero crítico.)*

**Dashboards:** `8 × 3.00` = **USD 24,00**

**Alarmas:** `25 × 0.10 + 5 × 0.30` = **USD 4,00**

| Componente | Escenario A (USD/mes) |
|---|---|
| Métricas personalizadas | 180.00 |
| API PutMetricData | 1.555,20 |
| Logs — ingesta | 675.00 |
| Logs — storage (mes 1) | 40.50 |
| Dashboards | 24.00 |
| Alarmas | 4.00 |
| **TOTAL A** | **≈ 2.478,70** |

---

## 3. Escenario B — Diseño optimizado (mantiene SLO / Error Budget EP1)

Hipótesis de SLO (continuidad EP1, procesos críticos agenda / CRM / pagos):

| Proceso | SLO orientativo | Ventana de detección suficiente |
|---|---|---|
| Agenda (confirmación vs solicitud) | ≥ 99,0 % efectividad en horario comercial | 1–5 min |
| CRM (oportunidades creadas) | ≥ 99,0 % éxito de escritura | 1–5 min |
| Pagos (p95 latencia / éxito) | p95 ≤ 2 s; éxito ≥ 99,5 % | 1 min en críticos |

Optimizaciones B (sin comprometer detección oportuna):

| Parámetro | A | B | Justificación SLO |
|---|---|---|---|
| Cardinalidad | `InstanceId` (600 series) | `Plataforma` + rol (≈ **50** series) | Fallas de negocio se detectan a nivel plataforma; InstanceId no mejora SLO comercial |
| Frecuencia | 10 s | **60 s** | Ventanas de Error Budget ≥ 1 min; 10 s no aporta señal útil vs costo |
| Batching | 1 métrica/call | **hasta 20 métricas/call** | Misma telemetría, menos API |
| Logs | DEBUG 1,5 GB/día · never | **INFO 0,3 GB/día · 14 días** | DEBUG no es requisito de SLO; retención 14 d cubre post-mortem típico |
| Dashboards | 8 | **3** (infra, negocio, costo) | Consolida sin perder cobertura |
| Alarmas | 25 + 5 HR | **12 estándar + 2 HR** (agenda/pagos) | Monitoreo por excepción en críticos |

### Cálculos B

**Métricas:** `50 × 0.30` = **USD 15,00**

**API:**  
Por instancia/plataforma: 1 PutMetricData/min con batch.  
Con 5 plataformas × 6 hosts aún emitiendo, pero agregando a serie de plataforma:  
`5 emisores efectivos × 1 call/min × 1.440 × 30` ≈ **216.000** calls  
*(si cada host sigue emitiendo batch 1/min: 30 × 43.200 = 1.296.000 — aún << A)*  
Usamos modelo “cada host batch 1/min”: **1.296.000** calls → `1.296.000/1000 × 0.01` = **USD 12,96**

**Logs ingesta:** `0,3 × 30 × 30` = **270 GB** → `270 × 0.50` = **USD 135,00**

**Logs storage (14 días ≈ 0,3×30×14 = 126 GB steady-state):** `126 × 0.03` = **USD 3,78**

**Dashboards:** `3 × 3` = **USD 9,00**

**Alarmas:** `12 × 0.10 + 2 × 0.30` = **USD 1,80**

| Componente | A (USD) | B (USD) | Ahorro |
|---|---|---|---|
| Métricas | 180.00 | 15.00 | 91,7 % |
| API | 1.555,20 | 12.96 | 99,2 % |
| Logs ingesta | 675.00 | 135.00 | 80,0 % |
| Logs storage | 40.50 | 3.78 | 90,7 % |
| Dashboards | 24.00 | 9.00 | 62,5 % |
| Alarmas | 4.00 | 1.80 | 55,0 % |
| **TOTAL** | **2.478,70** | **177,54** | **≈ 92,8 %** |

Ahorro mensual ≈ **USD 2.301** · Ahorro anual ≈ **USD 27.612**.

---

## 4. Umbral de alarma de costo (derivado de B)

Expresión Metric Math lab: `(m1/1000)*0.01` donde `m1` = `CallCount` de `PutMetricData` en `AWS/Usage`.

Costo API esperado B ≈ USD 12,96 / mes ≈ **USD 0,43 / día**.

Para periodo de evaluación de alarma (p. ej. 5 minutos):

- Calls esperados B (30 hosts × 1/min): 30 × 5 = **150** calls / 5 min  
- Costo 5 min: `(150/1000)*0.01` = **USD 0,0015**

Umbral propuesto lab (margen +50 % sobre ritmo B + holgura de pruebas):

- **Threshold = 0.01** sobre la expresión de costo en 5 minutos  
  (equivale a 1.000 PutMetricData en la ventana → ráfaga anómala vs baseline B)

Escenarios que detecta: script en bucle agresivo, pérdida de batching, reintroducción de 1 métrica/call a 10 s, mistconfiguration de agentes.

---

## 5. Parámetros para AWS Pricing Calculator

Crear dos estimaciones en https://calculator.aws/ (región **US East N. Virginia**):

### Escenario A
- CloudWatch Metrics: **600** custom metrics  
- CloudWatch APIs: **155.520.000** requests  
- CloudWatch Logs: ingest **1.350** GB; storage **1.350** GB (mes 1)  
- Dashboards: **8**  
- Alarms: **25** standard + **5** high-resolution  

### Escenario B
- Metrics: **50**  
- APIs: **1.296.000**  
- Logs: ingest **270** GB; storage **126** GB  
- Dashboards: **3**  
- Alarms: **12** standard + **2** high-resolution  

Guardar enlace público o PDF en `EP4/pricing/`.

---

## 6. Totales oficiales AWS Pricing Calculator (27/11/2026)

Fuente: exports JSON en `EP4/pricing/`.

| Escenario | USD/mes | USD/12 meses | Share |
|---|---|---|---|
| **A** | **2.435,28** | 29.223,36 | https://calculator.aws/#/estimate?id=9bde7fb204c4dcc93889c5a72e6814269f973032 |
| **B** | **165,98** | 1.991,76 | https://calculator.aws/#/estimate?id=6716bd5e65b0963c222bbb17880ac680c5bf2f22 |
| **Ahorro** | **≈ 2.269,30 (93,2 %)** | ≈ 27.232 | |

Los cálculos analíticos de las secciones 2–3 (lista sin Free Tier / storage sin comprimir) dan ≈ 2.478,70 / 177,54. El Calculator aplica Free Tier de dashboards y alarmas y estima archival de logs al ~15 % del ingest; por eso el total oficial es el de esta sección.
