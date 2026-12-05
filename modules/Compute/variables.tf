variable "ami_id" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "security_group" {
  type = string
}

variable "keypair" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "environment" {
  type = string
  description = "the environment"
}