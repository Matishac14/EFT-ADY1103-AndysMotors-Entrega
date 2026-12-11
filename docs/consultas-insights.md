# Logs Insights — EFT (origen EP3 + EP4)

# CloudWatch Logs Insights — AndysMotors EP3
# Log group: /andysmotors/plataformas
# Rango sugerido: cubrir toda la sesión de prueba (bitácora)

# -----------------------------------------------------------------------------
# Consulta 1 — Eventos críticos (warn/error reales, excluye activación manual)
# -----------------------------------------------------------------------------
fields @timestamp, servicio, nivel, mensaje, request_id, sucursal, destino, status, duracion_ms
| filter nivel = "warn" or nivel = "error"
| filter mensaje != "escenario de falla modificado"
| sort @timestamp desc
| limit 100

# Resumen (opcional, misma consulta 1 ampliada):
# fields servicio, mensaje
# | filter nivel = "warn" or nivel = "error"
# | filter mensaje != "escenario de falla modificado"
# | stats count(*) as eventos by servicio, mensaje
# | sort eventos desc

# -----------------------------------------------------------------------------
# Consulta 2 — Estadística: latencia promedio y p95 por servicio cada 5 min
# -----------------------------------------------------------------------------
fields @timestamp, servicio, duracion_ms
| filter ispresent(duracion_ms) and mensaje = "peticion atendida"
| stats avg(duracion_ms) as latencia_prom_ms,
        pct(duracion_ms, 95) as latencia_p95_ms
        by bin(5m), servicio
| sort @timestamp asc

# -----------------------------------------------------------------------------
# Consulta 3 — Atributos de negocio: agendamientos descartados por sucursal
# -----------------------------------------------------------------------------
fields @timestamp, sucursal, cliente_nombre, request_id
| filter mensaje = "agendamiento descartado sin persistir"
| stats count(*) as descartados,
        count_distinct(cliente_nombre) as clientes_afectados
        by sucursal
| sort descartados desc

---

-- =============================================================================
-- Logs Insights — AndysMotors (EP3 feedback + EP4)
-- REGLA: siempre seleccionar SOLO el log group /andysmotors/plataformas
--        y el rango absoluto de la ventana del escenario (bitácora UTC).
-- Nunca "All log groups" ni "Last 1 hour" genérico si la sesión fue otra.
-- =============================================================================

-- ---------- Consulta 1 · Eventos críticos (ventana agenda_silenciosa) ----------
-- Absolute time: T_inicio_agenda → T_fin_agenda (ej. 2026-11-04T21:34:00Z → 21:44:00Z)
fields @timestamp, @logStream, servicio, nivel, mensaje, request_id, sucursal, cliente_nombre, escenario, duracion_ms
| filter @logStream = "agenda" or servicio = "agenda"
| filter nivel = "warn" or nivel = "error"
| filter mensaje != "escenario de falla modificado"
| sort @timestamp asc
| limit 100

-- ---------- Consulta 2 · Latencia gateway_lento (ventana gateway) ----------
-- Absolute time: T_inicio_gateway → T_fin_gateway
-- Evidencia esperada: p95 gateway (y pagos) > 2000 ms (= umbral SLO pagos EP1)
fields @timestamp, servicio, ruta, duracion_ms, request_id, escenarios_activos
| filter ispresent(duracion_ms) and mensaje = "peticion atendida"
| filter servicio = "gateway" or servicio = "pagos" or @logStream = "gateway" or @logStream = "pagos"
| stats avg(duracion_ms) as latencia_prom_ms,
        pct(duracion_ms, 95) as latencia_p95_ms,
        max(duracion_ms) as latencia_max_ms,
        count(*) as peticiones
        by bin(1m), servicio
| sort @timestamp asc

-- Alternativa 2b · Solo eventos marcados del escenario (tras redeploy con warn explícito)
fields @timestamp, servicio, duracion_ms, request_id, escenario, umbral_slo_ms
| filter escenario = "gateway_lento" or mensaje = "proveedor externo con latencia elevada"
| stats count(*) as eventos_lentos,
        avg(duracion_ms) as prom_ms,
        pct(duracion_ms, 95) as p95_ms,
        max(duracion_ms) as max_ms
| sort eventos_lentos desc

-- ---------- Consulta 3 · Impacto comercial por sucursal (misma ventana agenda) ----------
fields @timestamp, sucursal, cliente_nombre, request_id
| filter mensaje = "agendamiento descartado sin persistir"
| stats count(*) as descartados,
        count_distinct(cliente_nombre) as clientes_afectados,
        count_distinct(request_id) as request_ids
        by sucursal
| sort descartados desc

-- ---------- Consulta 4 · MTTR operativo (timeline) ----------
-- Misma ventana agenda; sirve para minutos hasta alarma + request_id de muestra
fields @timestamp, mensaje, request_id, sucursal, cliente_nombre
| filter mensaje = "agendamiento descartado sin persistir"
| sort @timestamp asc
| limit 5
