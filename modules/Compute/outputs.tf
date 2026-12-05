output "aws_bastion" {
  value = aws_instance.bastion_server.id
}