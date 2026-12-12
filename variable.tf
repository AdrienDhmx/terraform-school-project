variable "instance_type" {
  description = "The type of instance to create"
  type        = string
  default     = "t3.medium"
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
