# CloudWatch — observabilidad EFT

```
cloudwatch/
  agent/amazon-cloudwatch-agent.json          # EP3: 6 plataformas → /andysmotors/plataformas
  dashboards/incidente-unificado.json.tftpl   # AC-4: body del dashboard (Terraform aplica)
```

Solo `logs` en el agent (CPU/mem → Prometheus/node_exporter). Retención 14 días.
