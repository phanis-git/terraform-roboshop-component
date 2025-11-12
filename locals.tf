locals {
    ami_id = data.aws_ami.joinDevops.id
    private_subnet_id = split("," , data.aws_ssm_parameter.private_subnet_ids.value)[0]
    common_tags = {
        Project = "roboshop"
        Environment = "dev"
        Terraform = true
    }
    common_name_suffix = "${var.project_name}-${var.environment_name}"
    sg_id = data.aws_ssm_parameter.sg_id.value
    vpc_id = data.aws_ssm_parameter.vpc_id.value
    private_subnet_ids = data.aws_ssm_parameter.private_subnet_ids.value

    tg_port = var.component == "frontend" ? 80 : 8080
    health_check_path = var.component == "frontend" ? "/" : "/health"
    listener_arn = var.component == "frontend" ? data.aws_ssm_parameter.frontend_alb_listener_arn.value : data.aws_ssm_parameter.backend_alb_listener_arn.value
    
    host_context = var.component == "frontend" ? "${var.project_name}-${var.environment_name}.${var.domain_name}" : "${var.component}.backend-alb-${var.environment_name}.${var.domain_name}"

}

