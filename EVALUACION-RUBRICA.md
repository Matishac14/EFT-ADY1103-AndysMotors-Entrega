# Autoevaluación contra la pauta EFT ADY1103

**Estudiante:** Matías Fernández Z. · **Sección:** 001V · **Fecha:** 11 de diciembre de 2026  

Escala de niveles de la pauta: Muy buen desempeño 100 % · Buen 80 % · Aceptable 60 % · Incipiente 30 % · No logrado 0 %.  

Conversión a **nota chilena (1,0–7,0):**  
`nota = 1,0 + 6,0 × (puntaje_total / 100)`.

La EFT pondera **Parte I Encargo (repo) 30 %** + **Parte II Presentación 70 %**.

---

## Parte I — Encargo técnico (repo) · 30 % del total

| # | Indicador | Pond. | Nivel asignado | Puntos | Justificación breve |
|---|---|---|---|---|---|
| 1 | Integra infra / aplicación / costos en el README | 3 % | **100 %** | **3,0** | Introducción y desarrollo articulan las tres capas y su correlación |
| 2 | Umbrales fundamentados en SLA/SLO | 3 % | **100 %** | **3,0** | Sección 2.2 + 4.5; umbrales Grafana evidentes (38, 39, 40, 52) |
| 3 | Prometheus: targets e ingesta | 5 % | **100 %** | **5,0** | Captura 28 con **9/9 UP** (plataformas, haproxy, node, prometheus) |
| 4 | ≥ 3 consultas PromQL con evidencia | 3 % | **100 %** | **3,0** | Consultas 1–4 en Graph (29–32) + CPU/RAM (46–47) |
| 5 | Archivos comentados en el repo | 2 % | **80 %** | **1,6** | Prometheus y Terraform comentados; agent JSON documentado en el informe (no admite comentarios inline) |
| 6 | Dashboard unificado CloudWatch | 5 % | **100 %** | **5,0** | Dashboard + Insights + métricas personalizadas (16, 33, 34, 50, 51) |
| 7 | Alarma + notificación SNS | 5 % | **100 %** | **5,0** | Correos Agenda/Pagos/CRM (35) + SNS confirmada (37); hallazgo de calibración en Pagos-Rechazos documentado |
| 8 | Tags FinOps estructurados | 2 % | **100 %** | **2,0** | Taxonomía TF + capturas 41 (`app`) y 42 (`monitoreo`) |
| 9 | Proyección costo-beneficio | 2 % | **100 %** | **2,0** | Sección 4.6 + `docs/proyeccion-financiera.md` + pricing EP4 |
| | **Subtotal Parte I** | **30 %** | | **29,0 / 30** | **96,7 % del encargo** |

**Nota solo del encargo (repo), normalizada a escala 1–7:**  
`1 + 6 × (29,0/30) = 1 + 6 × 0,9667 ≈` **6,8**

---

## Parte II — Presentación oral · 70 % del total

Aún no defendida. Evaluación **proyectada** si la defensa usa bien los GIF/capturas del repo (sin consola en vivo):

| # | Indicador | Pond. | Nivel proyectado | Puntos | Condición |
|---|---|---|---|---|---|
| 10 | Justifica alertas | 9 % | 80 % | 7,2 | Explicar umbrales y demora Agenda ~2 min vs 3 h del PM |
| 11 | Defensa de arquitectura | 9 % | 80–100 % | 7,2–9,0 | Prom/Grafana/CW + por qué alarmas en CW |
| 12 | Lenguaje mixto técnico-gerencial | 9 % | 80 % | 7,2 | Ensayar síntesis 10–15 min |
| 13 | Eficacia dashboards Grafana con GIF | 9 % | **100 %** | **9,0** | Material listo (4 GIF) |
| 14 | Trazabilidad métrica AWS | 18 % | 80–100 % | 14,4–18,0 | Flujo log → filtro → alarma → SNS (capturas 08–13, 33, 37) |
| 15 | Dashboard de Costos | 8 % | **100 %** | **8,0** | GIF + capturas 15/18/40 |
| 16 | Discurso FinOps gerencial | 8 % | 80–100 % | 6,4–8,0 | Relación ~1,2 % costo anual vs pérdida PM |
| | **Subtotal proyectado Parte II** | **70 %** | | **≈ 59–67 / 70** | Depende de la oral |

Sin presentación entregada/defendida, esos **70 puntos no están ganados** aún.

---

## Nota global estimada

| Escenario | Puntos / 100 | Nota (1–7) |
|---|---|---|
| **Solo repo publicado** (Parte I al 96,7 %; Parte II = 0) | 29,0 | **≈ 2,7** *(no representa la EFT completa)* |
| **Repo + defensa buena (≈ 85 % Parte II)** | 29,0 + 59,5 ≈ **88,5** | **≈ 6,3** |
| **Repo + defensa muy buena (≈ 95 % Parte II)** | 29,0 + 66,5 ≈ **95,5** | **≈ 6,7** |

Para la EFT completa, la nota decisiva es la **defensa (70 %)**. El repo está en rango **6,8 / 7** como producto técnico; con una oral sólida el conjunto apunta a **6,3–6,7**.

### Detalle menor que aún no suma al 7,0 del encargo

1. Captura dedicada del log group *Tags* (opcional; la taxonomía ya está en TF y en ambas EC2).  
2. PPT corto en `presentacion/` alineado a los GIF (Parte II).

---

*Autoevaluación orientativa; la nota oficial la asigna el docente con la pauta.*
