output "public_ip" {
  value       = aws_instance.ubuntu.public_ip
  description = "Public IP address of the Ubuntu instance"
  depends_on  = []
}

output "RDS_endpoint" {
  value       = aws_db_instance.default.endpoint
  description = "Endpoint of the RDS instance"
  depends_on  = []
}

output "webapp_public_ip" {
  value       = aws_instance.webapp.public_ip
  description = "Public IP address of the web app instance (phase 2)"
}
