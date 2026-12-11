# Consultas PromQL — EFT (base EP2 + fallas del incidente)

Datasource: Prometheus. Usar en Explore o en paneles de Grafana.

## Mínimo 3 (falla de infraestructura / RED)

```promql
# 1) Tasa de requests por servicio
sum by (servicio) (rate(http_requests_total[1m]))

# 2) Errores HTTP 5xx por servicio
sum by (servicio) (rate(http_requests_total{status_code=~"5.."}[2m]))

# 3) Latencia p95 por servicio (segundos)
histogram_quantile(0.95, sum by (le, servicio) (rate(http_request_duration_seconds_bucket[2m])))
```

## Negocio (punto ciego del post-mortem)

```promql
sum(rate(agendamientos_solicitados_total[2m]))
sum(rate(agendamientos_confirmados_total[2m]))
sum(rate(agendamientos_solicitados_total[2m])) - sum(rate(agendamientos_confirmados_total[2m]))

sum(rate(oportunidades_creadas_total[2m]))
sum(rate(oportunidades_vinculadas_total[2m]))

sum by (resultado) (rate(pagos_total[2m]))
```

## Host (node_exporter)

```promql
100 - avg(rate(node_cpu_seconds_total{mode="idle"}[1m])) * 100
100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)
```

## Dependencias (gateway_lento)

```promql
histogram_quantile(0.95, sum by (le, servicio, destino) (rate(dependencia_request_duration_seconds_bucket[2m])))
```
