resource "aws_launch_template" "web" {
  name          = "school-web-lt"
  image_id      = "ami-0d6dd9e8265d48906" # Ubuntu 24.04
  instance_type = var.instance_type
  key_name      = "vockey"

  iam_instance_profile {
    name = "LabInstanceProfile" # allows reading the Mydbsecret secret
  }

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.web.id]
  }

  user_data = filebase64("${path.module}/UserdataScript-phase-3.sh")

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "School Web App (ASG)"
    }
  }
}

resource "aws_autoscaling_group" "web" {
  name                = "school-web-asg"
  min_size            = var.asg_min_size
  desired_capacity    = var.asg_min_size
  max_size            = var.asg_max_size
  vpc_zone_identifier = [aws_subnet.main.id, aws_subnet.public_b.id]
  target_group_arns   = [aws_lb_target_group.web.arn]

  health_check_type         = "ELB"
  health_check_grace_period = 300
  default_instance_warmup   = 120

  launch_template {
    id      = aws_launch_template.web.id
    version = aws_launch_template.web.latest_version
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  depends_on = [aws_secretsmanager_secret_version.db]
}

resource "aws_autoscaling_policy" "cpu" {
  name                   = "school-web-cpu-target"
  autoscaling_group_name = aws_autoscaling_group.web.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.asg_cpu_target
  }
}
