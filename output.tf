output "app_url" {
  value       = "http://${aws_lb.web.dns_name}"
  description = "URL of the web app (Application Load Balancer)"
}

output "RDS_endpoint" {
  value       = aws_db_instance.default.endpoint
  description = "Endpoint of the RDS instance"
}

output "ecr_repository_url" {
  value       = aws_ecr_repository.web.repository_url
  description = "URL of the ECR repository holding the app image"
}

output "app_image" {
  value       = "${aws_ecr_repository.web.repository_url}@${data.aws_ecr_image.app.image_digest}"
  description = "Image (by digest) run by the web servers launched from now on"
}
