variable "internal" {
  type = bool
}
variable "alb_type" {
  type = string
}

variable "security_group" {
  type = string
}

variable "subnets" {
  type = list(string)
}

variable "vpc_id" {
  type = string
}

variable "name" {
  type = string
}

variable "certificate_arn" {
  type    = string
  default = null
}

variable "zone_id" {
  type    = string
  default = null
}

variable "zone_name" {
  type = string
}

variable "health_check_path" {
  type    = string
  default = "/"
}

variable "health_check_matcher" {
  type    = string
  default = "200"
}

variable "manage_dns" {
  type    = bool
  default = true
}

variable "subdomain1" {
  type    = string
  default = "tooling"
}

variable "subdomain2" {
  type    = string
  default = "wordpress"
}
variable "enable_https" {
  type    = bool
  default = false
}

variable "environment" {
  type = string
  description = "the environment"
}
