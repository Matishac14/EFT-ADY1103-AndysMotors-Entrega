# Configuración por SSM (consola) + vim

Flujo pensado para **entender** cada archivo:

1. Entras a la instancia por **SSM Session Manager en la consola AWS** (GUI).
2. Te quedas como `ssm-user` y antepones **`sudo`** a lo que necesite privilegios.
3. Creas el archivo con **`sudo vim`**.
4. En Cursor abres el archivo del repo, **copias el contenido** y lo pegas en vim.
5. Guardas y corres los **comandos de verificación** de ese paso.

Terraform solo dejó la infra (EC2, SG, alarmas, demo). Agent, Prometheus y Grafana se arman a mano aquí.

---

## Método de trabajo (vim + sudo)

En la sesión SSM (usuario `ssm-user`):

```bash
sudo vim /ruta/al/archivo
```

Dentro de vim:

1. `i` → modo inserción  
2. Pegar el contenido (Cmd+V / clic derecho)  
3. `Esc`  
4. `:wq` + Enter → guardar y salir  

Si pegaste mal: `:q!` (salir sin guardar) y vuelves a abrir.

Para revisar:

```bash
sudo cat /ruta/al/archivo
# o
sudo less /ruta/al/archivo
```

Regla: **`sudo` delante** de `vim`, `mkdir`, `cp`, `dnf`, `chmod`, `docker`, agent-ctl, etc.  
Sin `sudo`: `curl` a localhost, `python3` leyendo JSON que ya puedas leer, comandos `aws` en la Mac.

---

## Datos que anotas antes (consola o Mac)

En **EC2 → Instances**, anota:

| Rol        | Name tag   | Instance ID | IP privada | IP pública |
|------------|------------|-------------|------------|------------|
| App        | `app`      | `i-…`       | `172.31.…` | (opcional) |
| Monitoreo  | `monitoreo`| `i-…`       | (no hace falta) | `x.x.x.x` |

O desde la Mac (opcional):

```bash
export AWS_PROFILE=clases AWS_DEFAULT_REGION=us-east-1
cd /Users/mfernandezz/Downloads/observabilidad/EFT/eft-andysmotors-dev/terraform
terraform output
```

Necesitas sí o sí la **IP privada de app** para `prometheus.yml`.

---

## Cómo abrir SSM desde la GUI

1. Consola AWS → **EC2 → Instances**
2. Selecciona la instancia (`app` o `monitoreo`)
3. **Connect** → pestaña **Session Manager** → **Connect**
4. Quedas como `ssm-user` — **no hace falta** `sudo -i`; usa `sudo` en cada comando.

Abre **dos pestañas** de Session Manager si quieres: una en app y otra en mon.

---

# PARTE A — EC2 `app`

Conéctate a la instancia con **Name = app**.

## A1) Carpetas

```bash
sudo mkdir -p /opt/observabilidad /var/log/andysmotors
sudo ls -la /opt/observabilidad /var/log/andysmotors
```

**Verificar:** ambas rutas existen.

## A2) ¿El demo ya corre?

```bash
sudo docker ps --format 'table {{.Names}}\t{{.Status}}'
sudo ls -la /var/log/andysmotors/
sudo tail -n 2 /var/log/andysmotors/web.log 2>/dev/null || echo "Aun no hay web.log"
curl -s -o /dev/null -w "%{http_code}\n" http://localhost/
for p in 8081 8082 8083 8084 8085 8086; do echo -n "$p "; curl -s http://localhost:$p/health; echo; done
```

**Verificar:** contenedores `andys-*` Up/healthy; health `ok`.

## A3) JSON del CloudWatch Agent (vim)

**Repo (Cursor):**  
`observabilidad/cloudwatch/agent/amazon-cloudwatch-agent.json`

En SSM app:

```bash
sudo vim /opt/observabilidad/amazon-cloudwatch-agent.json
```

Copia todo el JSON del repo → pégalo en vim → `:wq`.

**Verificar:**

```bash
sudo python3 -m json.tool /opt/observabilidad/amazon-cloudwatch-agent.json >/dev/null && echo "JSON OK"
sudo head -n 8 /opt/observabilidad/amazon-cloudwatch-agent.json
sudo ls -la /opt/observabilidad/amazon-cloudwatch-agent.json
```

Debe imprimir `JSON OK`.

## A4) Instalar y arrancar el Agent

```bash
sudo dnf install -y amazon-cloudwatch-agent

sudo cp /opt/observabilidad/amazon-cloudwatch-agent.json \
  /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a status
```

**Verificar en SSM:** `"status": "running"` y `"configstatus": "configured"`.

**Verificar en consola AWS (GUI):**  
CloudWatch → Log groups → busca `/andysmotors/plataformas` (puede tardar 1–2 min) y streams `web`, `agenda`, etc.

Opcional desde Mac:

```bash
aws logs describe-log-groups --log-group-name-prefix /andysmotors \
  --query 'logGroups[].logGroupName' --output text
```

## A5) Compose de node_exporter (vim)

**Repo (Cursor):**  
`observabilidad/docker-compose.node-exporter.yml`

```bash
sudo vim /opt/observabilidad/docker-compose.node-exporter.yml
```

Copia el YAML del repo (comments + `services:`) → pega → `:wq`.

**Verificar archivo y levantar (ruta absoluta):**

```bash
sudo ls -la /opt/observabilidad/docker-compose.node-exporter.yml
sudo cat /opt/observabilidad/docker-compose.node-exporter.yml

sudo docker compose -f /opt/observabilidad/docker-compose.node-exporter.yml up -d
sudo docker ps --filter name=eft-node-exporter
curl -s http://localhost:9100/metrics | head -n 5
```

**Verificar:** contenedor `eft-node-exporter` Up; `/metrics` con texto Prometheus.

Parte A lista → cierra o deja la sesión de app; pasa a **monitoreo**.

---

# PARTE B — EC2 `monitoreo`

Conéctate por GUI a la instancia con **Name = monitoreo** (sigue como `ssm-user` + `sudo`).

## B1) Carpetas

```bash
sudo mkdir -p /opt/monitoring/prometheus \
  /opt/monitoring/grafana/provisioning/datasources \
  /opt/monitoring/grafana/provisioning/dashboards \
  /opt/monitoring/grafana/dashboards
sudo ls -R /opt/monitoring
```

**Verificar:** el árbol muestra `prometheus/`, `grafana/provisioning/...` y `grafana/dashboards/`.

## B2) `prometheus.yml` (vim) — IP privada de **app**

**Repo (Cursor):**  
`observabilidad/prometheus/prometheus.yml.tpl`

`__APP_HOST__` = **IP privada de la EC2 app** (no la pública, no la de mon).  
Anota esa IP antes (tabla de arriba).

```bash
sudo vim /opt/monitoring/prometheus/prometheus.yml
```

1. Copia el contenido del `.tpl` del repo.  
2. **Antes de guardar**, cambia a mano cada `__APP_HOST__` por la IP privada real, por ejemplo `172.31.30.142`.  
3. `:wq`

Ejemplo de línea final correcta:

```yaml
- targets: ["172.31.30.142:8081"]
```

`localhost:9090` se deja igual (Prometheus se scrapea a sí mismo en mon).

**Verificar:**

```bash
sudo grep 'targets:' /opt/monitoring/prometheus/prometheus.yml
sudo grep -c '__APP_HOST__' /opt/monitoring/prometheus/prometheus.yml
# el segundo comando debe imprimir 0
```

## B3) Datasource Grafana (vim)

**Repo:** `observabilidad/grafana/provisioning/datasources/prometheus.yml`

```bash
sudo vim /opt/monitoring/grafana/provisioning/datasources/datasource.yml
```

Copia el contenido del repo → pega → `:wq`.  
(El nombre en disco puede ser `datasource.yml`; el contenido es el mismo.)

**Repo:** `observabilidad/grafana/provisioning/dashboards/dashboards.yml`

```bash
sudo vim /opt/monitoring/grafana/provisioning/dashboards/dashboards.yml
```

Copia → pega → `:wq`.

**Verificar:**

```bash
sudo ls -la /opt/monitoring/grafana/provisioning/datasources/
sudo ls -la /opt/monitoring/grafana/provisioning/dashboards/
sudo head -n 5 /opt/monitoring/grafana/provisioning/datasources/datasource.yml
```

## B4) `docker-compose.yml` de mon (vim)

**Repo:** `observabilidad/docker-compose.yml`

```bash
sudo vim /opt/monitoring/docker-compose.yml
```

Copia el compose del repo → pega → `:wq`.

**Verificar:**

```bash
sudo ls -la /opt/monitoring/docker-compose.yml
sudo grep -E 'container_name|image:' /opt/monitoring/docker-compose.yml
```

## B5) `.env` y arranque

Misma clave que `grafana_admin_password` en `terraform/terraform.tfvars`.

```bash
sudo vim /opt/monitoring/.env
```

Una sola línea:

```bash
GRAFANA_PASSWORD=tu_clave_aqui
```

`:wq`, luego:

```bash
sudo chmod 600 /opt/monitoring/.env
cd /opt/monitoring
sudo docker compose --env-file /opt/monitoring/.env -f /opt/monitoring/docker-compose.yml up -d
```

**Verificar contenedores:**

```bash
sudo docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
# eft-prometheus  Up
# eft-grafana     Up
```

**Verificar Prometheus ready + targets:**

```bash
curl -s http://localhost:9090/-/ready
curl -s 'http://localhost:9090/api/v1/targets' | python3 - <<'PY'
import sys, json
t = json.load(sys.stdin)["data"]["activeTargets"]
up = sum(1 for x in t if x["health"] == "up")
print(f"{up}/{len(t)} UP")
for x in sorted(t, key=lambda z: z["labels"].get("instance","")):
    print(x["health"], x["labels"].get("job"), x["labels"].get("instance"))
PY
```

**Verificar:** idealmente `9/9 UP` (prometheus + 6 plataformas + haproxy + node).  
Si algo está DOWN: revisa IP en `prometheus.yml`, SG mon→app, y que node_exporter esté Up en app.

También en el navegador: `http://IP_PUBLICA_MON:9090/targets`.

**Verificar Grafana:**

```bash
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:3000/login
```

Navegador: `http://IP_PUBLICA_MON:3000` → `admin` / clave del `.env`.  
Connections → Prometheus → Save & test (verde).

---

# PARTE C — Dashboards (manual en UI)

Guía detallada (panel a panel, PromQL, widgets CW, Insights):  
**`implementacion/DASHBOARDS.md`**

Resumen:

1. Grafana → `EFT · Infraestructura` · `EFT · Negocio` · `EFT · Costos y Pérdidas`  
   (queries: `docs/consultas-promql.md`; umbrales: `docs/umbrales-sla-slo.md`).
2. Export JSON → `observabilidad/grafana/dashboards/`.
3. CloudWatch → dashboard `AndysMotors-Incidente-Unificado`  
   (layout: `observabilidad/cloudwatch/dashboards/incidente-unificado.json.tftpl`).
4. Logs Insights: `docs/consultas-insights.md` (log group `/andysmotors/plataformas`).

**Verificar alarmas / SNS (Mac o CloudShell):**

```bash
export AWS_PROFILE=clases AWS_DEFAULT_REGION=us-east-1
aws cloudwatch describe-alarms --alarm-name-prefix AndysMotors \
  --query 'MetricAlarms[].{Name:AlarmName,State:StateValue}' --output table
aws sns list-subscriptions \
  --query 'Subscriptions[?contains(TopicArn,`andysmotors`)].{Email:Endpoint,Arn:SubscriptionArn}' \
  --output table
```

**Verificar:** la suscripción SNS no diga `PendingConfirmation` (confirma el mail si hace falta).

---

# PARTE D — Simular incidente (SSM GUI → app)

Conéctate otra vez a **app** por Session Manager (`ssm-user` + `sudo` donde haga falta):

```bash
cd /opt/andysmotors/ADY1103-Activities/Casos/AndysMotors/eft
export ANDYS_ADMIN_TOKEN=andys-lab
python3 scripts/simular_incidente.py --plan
mkdir -p ~/evidencias
python3 scripts/simular_incidente.py --velocidad 12 --salida ~/evidencias
```

Si `cd` o el script fallan por permisos:

```bash
sudo -E env ANDYS_ADMIN_TOKEN=andys-lab python3 scripts/simular_incidente.py --plan
sudo mkdir -p /home/ssm-user/evidencias
sudo -E env ANDYS_ADMIN_TOKEN=andys-lab python3 scripts/simular_incidente.py --velocidad 12 --salida /home/ssm-user/evidencias
```

**Verificar durante/después:**

```bash
ls -lt ~/evidencias/ 2>/dev/null | head
sudo ls -lt /home/ssm-user/evidencias/ 2>/dev/null | head
```

En consola CloudWatch: alarmas `AndysMotors*` cambian de estado.  
En Grafana: paneles se mueven.  
Correo SNS si Agenda dispara.

Si quedan fallas artificiales:

```bash
cd /opt/andysmotors/ADY1103-Activities/Casos/AndysMotors/demo
export ANDYS_ADMIN_TOKEN=andys-lab
sudo -E env ANDYS_ADMIN_TOKEN=andys-lab ./scripts/escenario.sh apagar-todo
```

---

## Checklist rápido

| Paso | Dónde | Qué quedó |
|------|--------|-----------|
| A3–A4 | app | Agent running + log group |
| A5 | app | `eft-node-exporter` + `:9100` |
| B2 | mon | `prometheus.yml` con IP **privada app** |
| B5 | mon | `9/9 UP` + Grafana login |
| C | UI | dashboards + SNS confirmado |
| D | app | simulación + evidencias |
