variable "vpc_cidr" {
  type    = string
  default = null
}

variable "availability_zone_count" {
  description = "Number of availability zones and public/private subnet pairs (2-8)."
  type        = number
  default     = 2
  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 8 && floor(var.availability_zone_count) == var.availability_zone_count
    error_message = "availability_zone_count must be a whole number between 2 and 8."
  }
}

variable "aws_region" {
  type    = string
  default = "eu-north-1"
}

variable "bucket_name" {
  type    = string
  default = "chuks-bucket-new"
}

variable "bastion_admin_cidrs" {
  type = list(string)
}

variable "enable_bastion" {
  type    = bool
  default = false
  validation {
    condition     = !var.enable_bastion || (var.keypair != null && length(var.bastion_admin_cidrs) > 0)
    error_message = "When enabling the bastion, set keypair and at least one bastion_admin_cidrs entry."
  }
}

variable "security_group_prefix" {
  type    = string
  default = ""
}

variable "nginx_ingress" {
  type = list(number)
}

variable "data" {
  type = list(string)
}

variable "efs" {
  type = list(number)
}

variable "rds" {
  type = string
}

variable "rds_port" {
  type = number
}

variable "password" {
  type      = string
  sensitive = true
}

variable "rds_identifier" {
  type    = string
  default = "chuks-db-identifier"
}

variable "rds_kms_alias" {
  type    = string
  default = "alias/terraform_key"
}

variable "rds_final_snapshot_identifier" {
  type    = string
  default = "chuks-db-final-snapshot"
}

variable "external_lb_name" {
  type    = string
  default = "ext-lb"
}

variable "internal_lb_name" {
  type    = string
  default = "int-lb"
}

variable "wordpress_asg_name" {
  type    = string
  default = "chuks-wordpress"
}

variable "tooling_asg_name" {
  type    = string
  default = "chuks-tooling"
}

variable "bastion_instance_type" {
  type    = string
  default = "t3.micro"
}

variable "external_acm_certificate_arn" {
  type    = string
  default = null
}

variable "efs_name" {
  type = string
}

variable "access_points" {
  type = map(object({
    path        = string
    uid         = number
    gid         = number
    permissions = string
  }))

  default = {
    wordpress = {
      path        = "/wordpress"
      uid         = 1000
      gid         = 1000
      permissions = "0775"
    }
    tooling = {
      path        = "/tooling"
      uid         = 1001
      gid         = 1001
      permissions = "0775"
    }
  }
}


variable "internals" {
  type = bool
}

variable "internal" {
  type = bool
}

variable "alb_type" {
  type = string
}

variable "keypair" {
  type    = string
  default = null
}

variable "ext_ingress" {
  type = list(number)
}

variable "domain_name" {
  type    = string
  default = "chuksapp.online"
}

variable "environment" {
  type        = string
  description = "the environment"
}