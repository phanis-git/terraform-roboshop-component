# creating ec2 instance
resource "aws_instance" "main" {
  ami           = local.ami_id # Replace with a valid AMI ID for your region
  instance_type = var.instance_type
  vpc_security_group_ids = [local.sg_id] # Replace with a valid Security Group ID
  subnet_id     = local.private_subnet_id # Replace with a valid Subnet ID
  tags = merge(
    local.common_tags,
    {
        Name = "${local.common_name_suffix}-${var.component}"   # roboshop-dev-catalogue
    }
  )
# we can take remote exec or null provisioner
#   provisioner "remote-exec" { 
#   }
}

# configuring instance with ansible code
# Null resource  for doing remote exec
resource "terraform_data" "main" {
  triggers_replace = [
    aws_instance.main.id,    # here instance id change it will trigger , instance id changing means instances increasing or decreasing
  ]
  connection {
    type        = "ssh"
    user        = "ec2-user"
    password = "DevOps321"
    host        = aws_instance.main.private_ip  
  }
# terraform copy paste this file to catalogue server , top side we already have connection
   provisioner "file" {
        source      = "bootstrap.sh" # Path to the file on your local machine
        destination = "/tmp/bootstrap.sh" 
   }
     provisioner "remote-exec" {
    # command = "catalogue-hosts.sh"   # for single command
# inline for multiple commands
    inline = [ 
          "chmod +x /tmp/bootstrap.sh",
          # "sudo sh /tmp/catalogue.sh"     # if hard coaded
          "sudo sh /tmp/bootstrap.sh ${var.component} ${var.environment_name}"
     ]
  }
}

# Stop the instance
 resource "aws_ec2_instance_state" "main" {
      instance_id = aws_instance.main.id
      state       = "stopped"
      depends_on = [ terraform_data.main ]
    }

# Taking ami id
resource "aws_ami_from_instance" "main" {
  name               = "${local.common_name_suffix}-${var.component}-ami"
  source_instance_id = aws_ec2_instance_state.main.id
  depends_on = [ aws_ec2_instance_state.main ]
   tags = merge(
    local.common_tags,
    {
        Name = "${local.common_name_suffix}-${var.component}-ami"   # roboshop-dev-catalogue
    }
  )
}

# creating target group
resource "aws_lb_target_group" "main" {
  name     = "${local.common_name_suffix}-${var.component}"     # roboshop-dev-catalogue
  port     = local.tg_port   # if frontend 80 else  8080
  protocol = "HTTP"
  vpc_id   = local.vpc_id
   deregistration_delay = 60   # we shouldnot delete immediately the instance if traffic reduce , we should wait sometime because it may serving some traffic 
  health_check {
    healthy_threshold = 2
    interval = 10
    matcher = "200-299"
    path = local.health_check_path
    port = local.tg_port
    protocol = "HTTP"
    timeout = 2
    unhealthy_threshold = 2
  }
}


# Launch template
resource "aws_launch_template" "main" {
  name = "${local.common_name_suffix}-${var.component}"  
  image_id = aws_ami_from_instance.main.id
  instance_initiated_shutdown_behavior = "terminate"
  instance_type = "t3.micro"
  vpc_security_group_ids = [local.sg_id]

  # when we run terraform apply again, a new version is created with new ami id
  update_default_version = true
  tag_specifications {
    resource_type = "instance"
    tags = merge(
    local.common_tags,
    {
        Name = "${local.common_name_suffix}-${var.component}"   # roboshop-dev-catalogue
    }
  )
  }
  tag_specifications {
    resource_type = "volume"
     tags = merge(
    local.common_tags,
    {
        Name = "${local.common_name_suffix}-${var.component}"   # roboshop-dev-catalogue
    }
  )
  }
  tags = merge(
    local.common_tags,
    {
        Name = "${local.common_name_suffix}-${var.component}"   # roboshop-dev-catalogue
    }
  )
}


# Auto scaling group

resource "aws_autoscaling_group" "main" {
  name                      = "${local.common_name_suffix}-${var.component}"  
  max_size                  = 10
  min_size                  = 1
  health_check_grace_period = 100
  health_check_type         = "ELB"
  desired_capacity          = 1
  force_delete              = false
    launch_template {
    id      = aws_launch_template.main.id
    version = aws_launch_template.main.latest_version
    }    
  vpc_zone_identifier       = [local.private_subnet_ids]
  target_group_arns = [aws_lb_target_group.main.arn]

    instance_refresh {
      strategy = "Rolling"
      preferences {
        min_healthy_percentage = 50
      }
      triggers = ["launch_template"]
    }


 dynamic "tag" {
  for_each = merge(
    local.common_tags,
    {
      Name =  "${local.common_name_suffix}-${var.component}" 
    }
  )
  content {
      key                 = tag.key
    value               = tag.value
    propagate_at_launch = true
  }
  }

  timeouts {
    delete = "15m"
  }
}


resource "aws_autoscaling_policy" "main" {
  autoscaling_group_name = aws_autoscaling_group.main.name
  name =  "${local.common_name_suffix}-${var.component}"
  policy_type            = "TargetTrackingScaling"

   target_tracking_configuration {
     predefined_metric_specification {
       predefined_metric_type = "ASGAverageCPUUtilization"
     }
     target_value = 75.0
   }
}


resource "aws_lb_listener_rule" "main" {
  listener_arn = local.listener_arn  # catalogue.backend-alb-dev.devops-phani.fun
  priority = var.rule_priority
  action {
    type = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
  condition {
    host_header {
      values = [local.host_context]
    }
  }
}

resource "terraform_data" "main_local" {
  triggers_replace = [
    aws_instance.main.id
  ]
  
  depends_on = [aws_autoscaling_policy.main]
  provisioner "local-exec" {
    command = "aws ec2 terminate-instances --instance-ids ${aws_instance.main.id}"
  }
}
