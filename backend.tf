# Remote state shared by the developers and the CI/CD pipeline.
# The bucket is created once, outside of Terraform (see RENDU.md, phase 5).
terraform {
  backend "s3" {
    bucket       = "school-devops-tfstate-187556037909"
    key          = "school-web/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
