# README lab — Terraform (solo infra) + config manual + simular_incidente

## Qué hace / qué no hace Terraform

| Terraform `apply` | Manual (después) |
|---|---|
| 2 EC2 + SGs + tags | CloudWatch **Agent** (JSON) |
| Docker (+ demo en app) | **node_exporter** en app |
| Log group, filtros, alarmas, SNS | **Prometheus + Grafana** en mon |
| | **Dashboards** Grafana y CloudWatch |
| | Único script: `simular_incidente.py` |

Configs de referencia (no aplicadas por TF): `observabilidad/`.

---

## 1) Llaves

```bash
export AWS_PROFILE=clases AWS_DEFAULT_REGION=us-east-1
aws sts get-caller-identity
curl -s https://checkip.amazonaws.com   # admin_cidr = IP/32
```

---

## 2) Levantar solo infra

```bash
cd EFT/eft-andysmotors-dev/terraform
cp terraform.tfvars.example terraform.tfvars
# admin_cidr, alert_email, grafana_admin_password (esta última la usarás al armar Grafana a mano)

terraform init && terraform apply
terraform output urls
# Confirmar correo SNS
```

Espera ~5–10 min el user_data de la **app** (build del demo). Mon solo deja Docker listo.

---

## 3) Acceso: SSM (recomendado)

```bash
export AWS_PROFILE=clases AWS_DEFAULT_REGION=us-east-1
terraform output -raw app_instance_id   # → start-session
terraform output -raw mon_instance_id

aws ssm start-session --target "$(terraform output -raw app_instance_id)"
aws ssm start-session --target "$(terraform output -raw mon_instance_id)"
```

No hace falta SCP: en la sesión pegas los `tee <<'EOF'` de la guía SSM.

**Guía lista para pegar:** [`implementacion/CONFIG-SSM.md`](./implementacion/CONFIG-SSM.md)

---

## 4) Configurar a mano (por SSM)

Orden: **APP** (agent + node_exporter) → **MONITOREO** (Prometheus + Grafana) → dashboards UI → simular.

Detalle con bloques copy-paste: `implementacion/CONFIG-SSM.md`.

Resumen:

1. SSM app → instalar agent con JSON + `docker compose` node_exporter  
2. SSM mon → escribir `prometheus.yml` (IP privada app) + compose Prom/Grafana + `.env`  
3. Navegador: `:9090/targets` y Grafana `:3000`  
4. Dashboards Grafana a mano; CW unificado en consola  

Consultas: `docs/consultas-promql.md` · Umbrales: `docs/umbrales-sla-slo.md`

---

## 5) Validar infra base (tras apply, antes de agents)

**App:** `docker ps` (8 del caso), `curl -s http://localhost/ | head`  
**Mon:** `docker version` (aún sin contenedores de monitoreo hasta el paso 4.2)

---

## 6) Único script — simular incidente

En la **app** (SNS confirmado; agent y Prom ya recibiendo datos):

```bash
cd /opt/andysmotors/ADY1103-Activities/Casos/AndysMotors/eft
export ANDYS_ADMIN_TOKEN=andys-lab
mkdir -p ~/evidencias
python3 scripts/simular_incidente.py --velocidad 12 --salida ~/evidencias
```

Evidencias: GIFs dashboards, Targets UP, PromQL, alarmas + mail SNS, CW, tags, bitácora, JSON exportados.

---

## 7) Destruir

```bash
cd terraform && terraform destroy
```
