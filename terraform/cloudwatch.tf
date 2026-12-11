# ---------------------------------------------------------------------------
# CloudWatch / SNS (AC-4, AC-5, AC-6). EC2 y contenedores: compute.tf (user_data).
# ---------------------------------------------------------------------------

locals {
  ns = "AndysMotors/Negocio" # namespace de las metricas personalizadas
}

# --- Logs centralizados (AC-4) ---------------------------------------------

resource "aws_cloudwatch_log_group" "plataformas" {
  name              = "/andysmotors/plataformas"
  retention_in_days = 14 # nunca "no expira": hallazgo de costo

  tags = { Name = "andysmotors-plataformas" }
}

# --- Notificaciones (AC-5) -------------------------------------------------

resource "aws_sns_topic" "alertas" {
  name = "andysmotors-alertas"
  tags = { Name = "andysmotors-alertas" }
}

# Tras el apply llega un correo: hay que CONFIRMAR la suscripcion antes de simular.
resource "aws_sns_topic_subscription" "soporte" {
  topic_arn = aws_sns_topic.alertas.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# --- Filtros metricos: logs -> metrica personalizada -----------------------
# Solo cuentan eventos POSTERIORES a su creacion: crearlos antes de simular.
# default_value = 0 mantiene la serie continua (sin huecos) entre eventos.

resource "aws_cloudwatch_log_metric_filter" "agendamientos_descartados" {
  name           = "AgendamientosDescartados"
  log_group_name = aws_cloudwatch_log_group.plataformas.name
  # Evento warn de Agenda: respondio 201 pero no guardo (escenario agenda_silenciosa).
  pattern = "{ $.mensaje = \"agendamiento descartado sin persistir\" }"

  metric_transformation {
    name          = "AgendamientosDescartados"
    namespace     = local.ns
    value         = "1"
    unit          = "Count"
    default_value = "0"
  }
}

resource "aws_cloudwatch_log_metric_filter" "oportunidades_sin_cliente" {
  name           = "OportunidadesSinCliente"
  log_group_name = aws_cloudwatch_log_group.plataformas.name
  # Evento warn del CRM (escenario crm_huerfano).
  pattern = "{ $.mensaje = \"oportunidad creada sin cliente asociado\" }"

  metric_transformation {
    name          = "OportunidadesSinCliente"
    namespace     = local.ns
    value         = "1"
    unit          = "Count"
    default_value = "0"
  }
}

resource "aws_cloudwatch_log_metric_filter" "pagos_lentos" {
  name           = "PagosLentos"
  log_group_name = aws_cloudwatch_log_group.plataformas.name
  # Peticion de Pagos sobre el SLO de latencia (2 s), escenarios gateway_lento y db_lenta.
  pattern = "{ $.servicio = \"pagos\" && $.mensaje = \"peticion atendida\" && $.duracion_ms > 2000 }"

  metric_transformation {
    name          = "PagosLentos"
    namespace     = local.ns
    value         = "1"
    unit          = "Count"
    default_value = "0"
  }
}

resource "aws_cloudwatch_log_metric_filter" "pagos_rechazados" {
  name           = "PagosRechazados"
  log_group_name = aws_cloudwatch_log_group.plataformas.name
  # Pagos responde 402 cuando el proveedor rechaza (escenario gateway_rechazos).
  pattern = "{ $.servicio = \"pagos\" && $.mensaje = \"peticion atendida\" && $.status = 402 }"

  metric_transformation {
    name          = "PagosRechazados"
    namespace     = local.ns
    value         = "1"
    unit          = "Count"
    default_value = "0"
  }
}

resource "aws_cloudwatch_log_metric_filter" "errores_aplicacion" {
  name           = "ErroresAplicacion"
  log_group_name = aws_cloudwatch_log_group.plataformas.name
  pattern        = "{ $.nivel = \"error\" }"

  metric_transformation {
    name          = "ErroresAplicacion"
    namespace     = local.ns
    value         = "1"
    unit          = "Count"
    default_value = "0"
  }
}

# --- Alarmas (AC-5) --------------------------------------------------------
# Todas notifican a SNS al entrar en ALARM y al volver a OK.

resource "aws_cloudwatch_metric_alarm" "agenda_silenciosa" {
  alarm_name          = "AndysMotors-Agenda-Silenciosa"
  alarm_description   = "SLO exito de negocio Agenda >= 99 %: cualquier agendamiento descartado consume presupuesto de error. Normal = 0."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "AgendamientosDescartados"
  namespace           = local.ns
  statistic           = "Sum"
  period              = 60 # el post-mortem tardo 3 h 08 min: la meta es minutos
  evaluation_periods  = 1
  threshold           = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alertas.arn]
  ok_actions          = [aws_sns_topic.alertas.arn]
}

resource "aws_cloudwatch_metric_alarm" "crm_huerfano" {
  alarm_name          = "AndysMotors-CRM-Oportunidades-Huerfanas"
  alarm_description   = "Oportunidades creadas sin cliente asociado. Normal = 0; los vendedores no ven a sus clientes."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "OportunidadesSinCliente"
  namespace           = local.ns
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alertas.arn]
  ok_actions          = [aws_sns_topic.alertas.arn]
}

resource "aws_cloudwatch_metric_alarm" "pagos_rechazos" {
  alarm_name          = "AndysMotors-Pagos-Rechazos"
  alarm_description   = "Rechazos de Pagos (402) sobre la tasa normal de 4 %. Umbral 10 por 5 min: ~2,5x la linea base; ajustar tras la prueba."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "PagosRechazados"
  namespace           = local.ns
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 10
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alertas.arn]
  ok_actions          = [aws_sns_topic.alertas.arn]
}

resource "aws_cloudwatch_metric_alarm" "pagos_lentos" {
  alarm_name          = "AndysMotors-Pagos-Latencia"
  alarm_description   = "Latencia de Pagos sobre el SLO p95 <= 2 s. Umbral 5 peticiones lentas por 5 min; ajustar tras la prueba."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "PagosLentos"
  namespace           = local.ns
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 5
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alertas.arn]
  ok_actions          = [aws_sns_topic.alertas.arn]
}

# Dashboard CloudWatch: NO se crea aqui. JSON de referencia en
# observabilidad/cloudwatch/dashboards/ (importar a mano en la consola).

output "recursos" {
  value = {
    log_group = aws_cloudwatch_log_group.plataformas.name
    sns_topic = aws_sns_topic.alertas.arn
    alarmas = [
      aws_cloudwatch_metric_alarm.agenda_silenciosa.alarm_name,
      aws_cloudwatch_metric_alarm.crm_huerfano.alarm_name,
      aws_cloudwatch_metric_alarm.pagos_rechazos.alarm_name,
      aws_cloudwatch_metric_alarm.pagos_lentos.alarm_name,
    ]
    dashboard_json = "observabilidad/cloudwatch/dashboards/incidente-unificado.json.tftpl"
  }
}
