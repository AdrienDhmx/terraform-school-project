variable "instance_type" {
  description = "Instance type of the web servers"
  type        = string
  default     = "t3.micro"
}

variable "asg_min_size" {
  description = "Minimum (and initial) number of web servers, at least 2 for high availability"
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum number of web servers"
  type        = number
  default     = 4
}

variable "asg_cpu_target" {
  description = "Average CPU utilization (%) the Auto Scaling group tries to maintain"
  type        = number
  default     = 50
}

variable "app_image_tag" {
  description = "Tag of the app image in ECR; resolved to its digest for the web servers. The CI/CD pipeline moves \"latest\" to each validated build."
  type        = string
  default     = "latest"
}

variable "db_username" {
  description = "Master username of the RDS database"
  type        = string
  default     = "nodeapp"
}

variable "db_password" {
  description = "Master password of the RDS database (set it in terraform.tfvars, which is gitignored)"
  type        = string
  sensitive   = true
}
