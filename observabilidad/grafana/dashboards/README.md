# Dashboards Grafana (export JSON)

JSON del EFT (listos para importar):

| Archivo | Dashboard |
|---|---|
| `infraestructura.json` | EFT · 1 Infraestructura (tecnico) |
| `negocio.json` | EFT · 2 Negocio (gerencia) |
| `costos.json` | EFT · 3 Costos y Perdidas (gerencia) |

**Importar en Grafana:** Dashboards → New → Import → Upload JSON file (o pegar).  
Datasource UID debe ser `prometheus` (ya provisionado).  

Alternativa en mon: copiar a `/opt/monitoring/grafana/dashboards/` y reiniciar Grafana (~30 s el provider).

## Cómo exportar (desde Grafana)

1. Abre el dashboard → ⚙ Share → **Export** → **Save to file**  
   o Dashboard settings → JSON Model → copiar.
2. Guarda en esta carpeta con nombres fijos:

| Archivo | Dashboard |
|---|---|
| `infraestructura.json` | EFT · Infraestructura |
| `negocio.json` | EFT · Negocio |
| `costos.json` | EFT · Costos y Pérdidas |

3. Reinicia Grafana (o espera ~30 s): el provider en `provisioning/dashboards/` los carga solos.

```bash
# en la EC2
cd ~/eft-andysmotors-dev/observabilidad && docker compose restart grafana
```

Consultas de partida: `docs/consultas-promql.md`. Umbrales: `docs/umbrales-sla-slo.md`.
