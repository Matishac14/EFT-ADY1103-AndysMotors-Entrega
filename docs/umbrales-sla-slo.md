# Umbrales de alerta — anclados al post-mortem (sección 2.3)

| SLI | SLO (horario comercial) | SLA | Uso en paneles/alarmas |
|---|---|---|---|
| Disponibilidad técnica | ≥ 99,5 % | ≥ 99,0 % | 5xx ≤ 0,5 % (verde) / ≤ 1 % (amarillo) |
| Latencia p95 | ≤ 2 s | ≤ 3 s | Verde ≤ 2 · amarillo 2–3 · rojo > 3 |
| Éxito de negocio (agenda) | ≥ 99 % | ≥ 98 % | confirmados/solicitados |

## Alarmas CloudWatch (ya en `terraform/`)

| Alarma | Métrica | Umbral | Fundamento |
|---|---|---|---|
| Agenda-Silenciosa | AgendamientosDescartados | ≥ 1 / 1 min | Normal = 0; cualquier descarte consume el SLO 99 % |
| CRM-Oportunidades-Huerfanas | OportunidadesSinCliente | ≥ 1 / 1 min | crm_huerfano |
| Pagos-Latencia | PagosLentos (> 2 s) | ≥ 5 / 5 min | SLO p95 ≤ 2 s |
| Pagos-Rechazos | PagosRechazados (402) | ≥ 10 / 5 min | Sobre tasa normal 4 % |

## Parámetros económicos (dashboard Costos — sección 4.2)

| Evento | Valor esperado |
|---|---|
| 1 agendamiento no guardado | CLP 279.720 |
| 1 oportunidad sin cliente | CLP 186.480 |
| 1 reserva no pagada (abandono 22 %, sobre 4 % normal) | CLP 1.132.200 |
| Impacto directo del incidente | CLP 154.843.440 |
