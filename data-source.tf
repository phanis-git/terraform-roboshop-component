# fetching ami_id from aws account
data "aws_ami" "joinDevops" {
    owners           = ["973714476881"]
    most_recent      = true
 
    filter {
        name   = "name"
        values = ["RHEL-9-DevOps-Practice"]
    }

    filter {
        name   = "root-device-type"
        values = ["ebs"]
    }

    filter {
        name   = "virtualization-type"
        values = ["hvm"]
    }
}
data "aws_ssm_parameter" "private_subnet_ids" {
  name = "/${var.project_name}/${var.environment_name}/private_subnet_ids"
}
data "aws_ssm_parameter" "sg_id" {
  name = "/${var.project_name}/${var.environment_name}/${var.component}"
}
data "aws_ssm_parameter" "vpc_id" {
  name = "/${var.project_name}/${var.environment_name}/vpc_id"
}
data "aws_ssm_parameter" "backend_alb_listener_arn" {
 name = "/${var.project_name}/${var.environment_name}/backend_alb_listener_arn"
}
data "aws_ssm_parameter" "frontend_alb_listener_arn" {
 name = "/${var.project_name}/${var.environment_name}/frontend_alb_listener_arn"
}