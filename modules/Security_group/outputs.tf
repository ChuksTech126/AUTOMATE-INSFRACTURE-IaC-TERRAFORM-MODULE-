output "ext_sg_arn" {
  value = aws_security_group.ext_SG.arn
}

output "ext_sg_id" {
  value = aws_security_group.ext_SG.id
}

output "bastion_SG_id" {
  value = aws_security_group.bastion_SG.id
}

output "nginx_SG_id" {
  value = aws_security_group.nginx_SG.id
}

output "int_lb_SG_id" {
  value = aws_security_group.int_lb_SG.id
}

output "data_SG_id" {
  value = aws_security_group.data_SG.id
}

output "efs_id" {
  value = aws_security_group.efs_SG.id
}

output "webserver_sg_id" {
  value = aws_security_group.webserver_SG.id
}