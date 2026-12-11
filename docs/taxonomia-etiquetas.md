# Taxonomía de etiquetas — AndysMotors EFT

Convenciones: `PascalCase` en claves; valores en `kebab-case`; sin espacios ni acentos.
Origen: EP4, con `Proyecto` actualizado al EFT.

| Clave | Pregunta | Valores | Convención |
|---|---|---|---|
| `Entorno` | ¿Ciclo de vida? | `lab`, `dev`, `staging`, `prod` | Obligatorio |
| `Responsable` | ¿Quién responde el gasto? | `sre-observabilidad`, … | Obligatorio (equipo) |
| `CentroDeCostos` | ¿Centro contable? | `cc-observabilidad`, … | Prefijo `cc-` |
| `Proyecto` | ¿Iniciativa? | `andysmotors-eft` | Obligatorio |
| `Plataforma` | ¿Sistema de negocio? | `web`, `crm`, `stock`, `agenda`, `pagos`, `gateway`, `transversal` | Propia del caso |

## Valores en Learner Lab

| Clave | Valor |
|---|---|
| Entorno | `lab` |
| Responsable | `sre-observabilidad` |
| CentroDeCostos | `cc-observabilidad` |
| Proyecto | `andysmotors-eft` |
| Plataforma | según recurso (`transversal` si es común) |

Aplicación: `scripts/crear-ec2.sh` (EC2/SG/volumen) + `terraform/` `default_tags` + `scripts/etiquetar-recursos.sh`.
