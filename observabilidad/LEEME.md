# Configuraciones (SoT) — se aplican a MANO tras terraform apply

| Ruta | Dónde / cuándo |
|---|---|
| `cloudwatch/agent/*.json` | EC2 app → CloudWatch Agent |
| `docker-compose.node-exporter.yml` | EC2 app |
| `prometheus/prometheus.yml.tpl` | EC2 mon → generar `.yml` con IP privada app |
| `docker-compose.yml` | EC2 mon → Prometheus + Grafana |
| `grafana/dashboards/` | Export desde la UI |
| `cloudwatch/dashboards/*.tftpl` | Dashboard CW en consola (AC-4) |

Terraform NO aplica estos archivos. Ver `README-LAB.md` §4.
