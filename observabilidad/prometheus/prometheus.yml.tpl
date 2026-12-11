# ---------------------------------------------------------------------------
# prometheus.yml - EFT ADY1103 / Andys Motors (INC-2026-1114)
#
# Arquitectura de 2 instancias (continuidad EP2):
#   - Prometheus corre en la EC2 de MONITOREO (network_mode: host).
#   - Las plataformas y node_exporter viven en la EC2 de APP.
#   - 172.31.30.142 se reemplaza por la IP PRIVADA de la app al desplegar
#     (scripts/iniciar-monitoreo.sh). Las IP privadas se conservan al stop/start;
#     las publicas cambian.
# ---------------------------------------------------------------------------

global:
  # 15 s: ventana suficiente para ver una falla de 3 min (la mas corta del
  # incidente a velocidad x12) con ~12 muestras, sin inflar el almacenamiento.
  scrape_interval: 15s
  # Misma cadencia para evaluar reglas (no hay reglas de alerta en Prometheus:
  # las alarmas operativas viven en CloudWatch, AC-5).
  evaluation_interval: 15s
  external_labels:
    entorno: "lab"
    proyecto: "andysmotors-eft"

scrape_configs:

  # 1) Prometheus se monitorea a si mismo (EC2 mon).
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090"]

  # 2) Las seis plataformas del caso en la EC2 app.
  #    Cada una expone metricas tecnicas (RED) y de negocio en /metrics.
  - job_name: "andys-plataformas"
    metrics_path: /metrics
    static_configs:
      - targets: ["172.31.30.142:8081"]
        labels: { plataforma: "web", rol: "app" }
      - targets: ["172.31.30.142:8082"]
        labels: { plataforma: "stock", rol: "app" }
      - targets: ["172.31.30.142:8083"]
        labels: { plataforma: "agenda", rol: "app" }
      - targets: ["172.31.30.142:8084"]
        labels: { plataforma: "crm", rol: "app" }
      - targets: ["172.31.30.142:8085"]
        labels: { plataforma: "pagos", rol: "app" }
      - targets: ["172.31.30.142:8086"]
        labels: { plataforma: "gateway", rol: "app" }

  # 3) HAProxy en la EC2 app (exporter integrado).
  - job_name: "haproxy"
    metrics_path: /metrics
    static_configs:
      - targets: ["172.31.30.142:8404"]
        labels: { plataforma: "borde", rol: "app" }

  # 4) node_exporter en la EC2 app (CPU, memoria, disco, red) — AC-1.
  - job_name: "node"
    static_configs:
      - targets: ["172.31.30.142:9100"]
        labels: { plataforma: "ec2-app", rol: "app" }
