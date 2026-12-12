resource "aws_db_instance" "default" {
  identifier           = "school-students-db"
  allocated_storage    = 10
  db_name              = "STUDENTS"
  engine               = "mysql"
  engine_version       = "8.0"
  instance_class       = "db.t3.micro"
  username             = var.db_username
  password             = var.db_password
  parameter_group_name = "default.mysql8.0"
  skip_final_snapshot  = true

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
}

# Credentials read by the web app at startup (secret name is hardcoded in app/config/config.js)
resource "aws_secretsmanager_secret" "db" {
  name        = "Mydbsecret"
  description = "Database secret for web app"
}

resource "aws_secretsmanager_secret_version" "db" {
  secret_id = aws_secretsmanager_secret.db.id
  secret_string = jsonencode({
    user     = var.db_username
    password = var.db_password
    host     = aws_db_instance.default.address
    db       = aws_db_instance.default.db_name
  })
}
