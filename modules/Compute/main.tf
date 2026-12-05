resource "aws_instance" "bastion_server" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  key_name                    = var.keypair
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group]
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "${var.environment} - bastion-server"
  }
}