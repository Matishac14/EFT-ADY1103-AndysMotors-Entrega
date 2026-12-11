# EFT ADY1103 — Andys Motors · Paquete de entrega

**Asignatura:** Monitoreo y Observabilidad (ADY1103)  
**Caso:** Andys Motors — INC-2026-1114  
**Estudiante:** Matías Fernández Z. · **Sección:** 001V · **Fecha:** 11 de diciembre de 2026  
**Estado:** carpeta lista para revisión local. **Aún no publicada en GitHub.**

Este directorio es el repositorio de entrega de la Evaluación Final Transversal. Contiene el informe, la infraestructura, la configuración de observabilidad, el post-mortem, las evidencias y la pauta.

---

## Cómo navegar

| Qué necesitas | Dónde está |
|---|---|
| **Informe técnico (documento principal)** | [`README.md`](./README.md) |
| **Autoevaluación vs rúbrica** | [`EVALUACION-RUBRICA.md`](./EVALUACION-RUBRICA.md) |
| **Post-mortem del incidente** | [`caso/eft/POST-MORTEM.md`](./caso/eft/POST-MORTEM.md) |
| **Pauta / instrucciones del docente** | [`docs/pauta/`](./docs/pauta/) |
| **Evidencias** (capturas, GIF, bitácora) | [`evidencias/`](./evidencias/) · índice: [`evidencias/INDICE.md`](./evidencias/INDICE.md) |
| **Infraestructura (Terraform)** | [`terraform/`](./terraform/) |
| **Observabilidad** (Prometheus, Grafana, agent, CW) | [`observabilidad/`](./observabilidad/) |
| **Guía de laboratorio** | [`README-LAB.md`](./README-LAB.md) · SSM: [`implementacion/CONFIG-SSM.md`](./implementacion/CONFIG-SSM.md) |
| **Consultas y umbrales** | [`docs/`](./docs/) |
| **Simulación del incidente** | [`caso/eft/scripts/simular_incidente.py`](./caso/eft/scripts/simular_incidente.py) |
| **Demo Andys Motors** | [`caso/demo/`](./caso/demo/) |
| **Pricing EP4 (referencia FinOps)** | [`docs/pricing-ep4/`](./docs/pricing-ep4/) |
| **Presentación** | [`presentacion/`](./presentacion/) (material visual en `evidencias/gifs/`) |

---

## Estructura del repositorio

```
EFT-ADY1103-AndysMotors-Entrega/
├── ENTREGA.md                 ← este índice
├── README.md                  ← informe EFT (AC-1 … AC-7)
├── README-LAB.md              ← cómo levantar el lab
├── terraform/                 ← 2 EC2, SG, log group, filtros, alarmas, SNS, tags
├── observabilidad/
│   ├── prometheus/            ← scrape config (comentado)
│   ├── grafana/               ← dashboards + provisioning
│   ├── cloudwatch/            ← agent JSON + dashboard unificado
│   └── docker-compose*.yml
├── caso/
│   ├── eft/
│   │   ├── POST-MORTEM.md     ← INC-2026-1114
│   │   └── scripts/simular_incidente.py
│   └── demo/                  ← plataformas Andys Motors
├── evidencias/
│   ├── INDICE.md
│   ├── capturas/              ← antes / durante / después + PromQL + umbrales + tags
│   ├── gifs/                  ← 4 GIF dinámicos
│   └── bitacoras/
├── docs/
│   ├── pauta/                 ← PDF instrucciones/rúbrica
│   ├── pricing-ep4/           ← exports Pricing Calculator (EP4)
│   ├── consultas-promql.md
│   ├── consultas-insights.md
│   ├── umbrales-sla-slo.md
│   ├── taxonomia-etiquetas.md
│   └── proyeccion-financiera.md
├── implementacion/
│   ├── CONFIG-SSM.md
│   └── DASHBOARDS.md
└── presentacion/              ← soporte de defensa (PPT según convocatoria)
```

---

## Mapa rápido a la rúbrica / informe

| Requisito típico | Ubicación |
|---|---|
| Informe con estructura exigida | `README.md` |
| Declaración de uso de IA | `README.md` (inicio) |
| Post-mortem / contexto del incidente | `caso/eft/POST-MORTEM.md` |
| Prometheus + Grafana + node_exporter | `observabilidad/` + capturas 28–32, 38–40 |
| CloudWatch logs, métricas, alarmas, SNS | `terraform/cloudwatch.tf` + capturas 09, 33, 34, 37, 50, 51 |
| Dashboards (infra / negocio / costos) | `observabilidad/grafana/dashboards-corregidos/` + GIF |
| Evidencias dinámicas | `evidencias/gifs/` |
| Tags FinOps | `docs/taxonomia-etiquetas.md` + captura 41 |
| Proyección financiera | `docs/proyeccion-financiera.md` + sección 4.6 del informe |
| Código / configs comentados | `observabilidad/prometheus/`, `terraform/` |
| Reproducibilidad del lab | `README-LAB.md` + `implementacion/` |

Detalle de cumplimiento: sección 7.3 del [`README.md`](./README.md).

---

## Antes de publicar en GitHub

1. Revisar que no haya secretos: usar solo `terraform/terraform.tfvars.example` (no subir `.tfvars` con clave de Grafana).
2. Crear el repo remoto y hacer `git remote add` + `git push` cuando el docente lo pida.
3. La presentación oral (Parte II, 70 %) se apoya en los GIF de `evidencias/gifs/`; el PPT va en `presentacion/` si la convocatoria lo pide.

```bash
cd EFT/EFT-ADY1103-AndysMotors-Entrega
# Ya hay git local. Cuando toque publicar:
# gh repo create ... --source=. --private
# git push -u origin main
```

---

## Secretos y exclusiones

No van en este paquete (ver `.gitignore`):

- `terraform/terraform.tfvars` (password Grafana, email)
- `terraform/*.tfstate` y `.terraform/`
- `observabilidad/.env`, `caso/demo/.env`
- `*.pem` / credenciales AWS
