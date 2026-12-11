variable "aws_region" {
  description = "Region del Learner Lab."
  type        = string
  default     = "us-east-1"
}

variable "key_name" {
  description = "Par de llaves EC2 (Learner Lab: vockey)."
  type        = string
  default     = "vockey"
}

variable "admin_cidr" {
  description = "Tu IP publica /32 para SSH, Grafana y Prometheus. Ej: curl -s https://checkip.amazonaws.com → x.x.x.x/32"
  type        = string
}

variable "alert_email" {
  description = "Correo SNS (hay que confirmar la suscripcion antes de simular)."
  type        = string
}

variable "grafana_admin_password" {
  description = "Clave admin de Grafana en la EC2 mon."
  type        = string
  sensitive   = true
}

variable "admin_token" {
  description = "Token /admin/fallas del caso (ANDYS_ADMIN_TOKEN)."
  type        = string
  sensitive   = true
  default     = "andys-lab"
}

variable "db_password" {
  description = "Password Postgres del demo en la EC2 app."
  type        = string
  sensitive   = true
  default     = "Andys.Lab_2026"
}

variable "instance_type_app" {
  description = "EC2 app: 8 contenedores del caso + node_exporter + CW Agent."
  type        = string
  default     = "t3.medium"
}

variable "instance_type_mon" {
  description = "EC2 mon: Prometheus + Grafana."
  type        = string
  default     = "t3.small"
}

variable "demo_repo_url" {
  description = "Repo del caso (demo). Por defecto el del docente."
  type        = string
  default     = "https://github.com/asanchezo-duoc/ADY1103-Activities.git"
}

variable "tags" {
  description = "Taxonomia FinOps (EP4) via default_tags."
  type        = map(string)
  default = {
    Entorno        = "lab"
    Responsable    = "sre-observabilidad"
    CentroDeCostos = "cc-observabilidad"
    Proyecto       = "andysmotors-eft"
    Plataforma     = "transversal"
  }
}
