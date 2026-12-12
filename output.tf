output "app_url" {
  value       = "http://${aws_lb.web.dns_name}"
  description = "URL of the web app (Application Load Balancer)"
}

output "RDS_endpoint" {
  value       = aws_db_instance.default.endpoint
  description = "Endpoint of the RDS instance"
}
