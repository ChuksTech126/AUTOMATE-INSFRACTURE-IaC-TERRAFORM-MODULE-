output "s3_arn" {
  value = aws_s3_bucket.chuks_new_bucket.arn
}


output "root_vpc_id" {
  value = module.Networking.vpc_id
}

output "root_ext_Sg_id" {
  value = module.Security_group.ext_sg_id
}

output "root_nginx_SG_id" {
  value = module.Security_group.nginx_SG_id
}

output "root_bastion_SG_id" {
  value = module.Security_group.bastion_SG_id
}

output "root_int_lb_SG_id" {
  value = module.Security_group.int_lb_SG_id
}

output "root_data_SG_id" {
  value = module.Security_group.data_SG_id
}

output "root_efs_id" {
  value = module.Security_group.efs_id
}

output "root_db_id" {
  value = module.rds.db_id
}

output "ami_id" {
  value = data.aws_ami.ami.id
}

output "root_aws_bastion" {
  value = module.bastion_instance.aws_bastion
}

output "zone_id" {
  value = data.aws_route53_zone.main.zone_id
}