output "app_instance_id" {
  value = aws_instance.app.id
}

output "mon_instance_id" {
  value = aws_instance.mon.id
}

output "app_public_ip" {
  value = aws_instance.app.public_ip
}

output "app_private_ip" {
  value = aws_instance.app.private_ip
}

output "mon_public_ip" {
  value = aws_instance.mon.public_ip
}

output "urls" {
  value = {
    sitio   = "http://${aws_instance.app.public_ip}"
    ssh_app = "ssh -i vockey.pem ec2-user@${aws_instance.app.public_ip}"
    ssh_mon = "ssh -i vockey.pem ec2-user@${aws_instance.mon.public_ip}"
    ssm_app = "aws ssm start-session --target ${aws_instance.app.id}"
    ssm_mon = "aws ssm start-session --target ${aws_instance.mon.id}"
  }
}

output "siguiente_manual" {
  description = "Tras terraform apply: configurar agent/Prometheus/Grafana a mano (ver README-LAB.md)."
  value       = <<-EOT
    1) APP: instalar CW Agent con observabilidad/cloudwatch/agent/amazon-cloudwatch-agent.json
       y node_exporter (observabilidad/docker-compose.node-exporter.yml)
    2) MON: copiar observabilidad/, generar prometheus.yml desde .tpl con APP_PRIVATE_IP=${aws_instance.app.private_ip}
       docker compose up (Prometheus+Grafana). Dashboards: crear en UI y exportar JSON.
    3) CW dashboard: importar/crear desde observabilidad/cloudwatch/dashboards/ (consola)
    4) Unico script: simular_incidente.py en la EC2 app
  EOT
}

output "simular_incidente" {
  value = <<-EOT
    cd /opt/andysmotors/ADY1103-Activities/Casos/AndysMotors/eft
    export ANDYS_ADMIN_TOKEN=andys-lab
    python3 scripts/simular_incidente.py --velocidad 12 --salida ~/evidencias
  EOT
}
