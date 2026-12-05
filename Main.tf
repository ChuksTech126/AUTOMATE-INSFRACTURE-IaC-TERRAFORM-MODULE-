resource "aws_s3_bucket" "chuks_new_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_versioning" "chuks_bucket_versioning" {
  bucket = aws_s3_bucket.chuks_new_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "chuks_bucket_encrypt" {
  bucket = aws_s3_bucket.chuks_new_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "public_blocked" {
  bucket = aws_s3_bucket.chuks_new_bucket.id

  ignore_public_acls      = true
  block_public_acls       = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "require_tls" {
  bucket = aws_s3_bucket.chuks_new_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource = [
        aws_s3_bucket.chuks_new_bucket.arn,
        "${aws_s3_bucket.chuks_new_bucket.arn}/*"
      ]
      Condition = {
        Bool = {
          "aws:SecureTransport" = "false"
        }
      }
    }]
  })
}

moved {
  from = module.ext_lb.aws_route53_record.tooling
  to   = module.ext_lb.aws_route53_record.tooling[0]
}

moved {
  from = module.ext_lb.aws_route53_record.wordpress
  to   = module.ext_lb.aws_route53_record.wordpress[0]
}

locals {
  external_ingress_ports = [80, 443]
}

module "Networking" {
  source                  = "./modules/Networking"
  vpc_cidr                = var.vpc_cidr
  availability_zone_count = var.availability_zone_count
  environment             = var.environment
}


module "Security_group" {
  source = "./modules/Security_group"

  ext_ingress         = var.ext_ingress
  nginx_ingress       = var.nginx_ingress
  data                = var.data
  efs                 = var.efs
  vpc_id              = module.Networking.vpc_id
  bastion_admin_cidrs = var.bastion_admin_cidrs
  name_prefix         = var.security_group_prefix
  environment         = var.environment
}

module "rds" {

  source = "./modules/Rds"

  rds                       = var.rds
  rds_port                  = var.rds_port
  identifier                = var.rds_identifier
  kms_alias                 = var.rds_kms_alias
  final_snapshot_identifier = var.rds_final_snapshot_identifier
  subnet_ids                = module.Networking.subnet_ids
  data_SG_id                = module.Security_group.data_SG_id
  password                  = var.password
  environment               = var.environment

}

module "efs" {

  source         = "./modules/Efs"
  name           = var.efs_name
  security_group = module.Security_group.efs_id
  subnet_ids     = module.Networking.subnet_ids
  kms_key_arn    = module.rds.key_arn
  kms_key_id     = module.rds.key_id
  access_points  = var.access_points
  environment    = var.environment
}

module "wordpress_int_lb" {
  source               = "./modules/Alb"
  name                 = "wordpress-int-lb"
  alb_type             = var.alb_type
  internal             = true
  security_group       = module.Security_group.int_lb_SG_id
  subnets              = module.Networking.subnet_ids
  vpc_id               = module.Networking.vpc_id
  zone_id              = data.aws_route53_zone.main.zone_id
  zone_name            = data.aws_route53_zone.main.name
  health_check_matcher = "200-399"
  manage_dns           = false
  environment          = var.environment
}

module "tooling_int_lb" {
  source            = "./modules/Alb"
  name              = "tooling-int-lb"
  alb_type          = var.alb_type
  internal          = true
  security_group    = module.Security_group.int_lb_SG_id
  subnets           = module.Networking.subnet_ids
  vpc_id            = module.Networking.vpc_id
  zone_id           = data.aws_route53_zone.main.zone_id
  zone_name         = data.aws_route53_zone.main.name
  health_check_path = "/login.php"
  manage_dns        = false
  environment       = var.environment
}

module "ext_lb" {
  source            = "./modules/Alb"
  name              = var.external_lb_name
  alb_type          = var.alb_type
  internal          = var.internals
  subnets           = module.Networking.public_subnet_ids
  security_group    = module.Security_group.ext_sg_id
  vpc_id            = module.Networking.vpc_id
  zone_id           = data.aws_route53_zone.main.zone_id
  zone_name         = data.aws_route53_zone.main.name
  health_check_path = "/healthz"
  enable_https      = true
  certificate_arn   = aws_acm_certificate_validation.chuksapp.certificate_arn
  environment       = var.environment
  subdomain1        = "${var.environment}-tooling"
  subdomain2        = "${var.environment}-wordpress"
}

module "wordpress_asg" {
  source            = "./modules/Asg"
  name              = var.wordpress_asg_name
  ami_id            = data.aws_ami.ami.id
  subnet_ids        = module.Networking.subnet_ids
  security_group_id = module.Security_group.webserver_sg_id
  target_group_arns = [module.wordpress_int_lb.target_group_arns]
  min_size          = 1
  max_size          = 1
  desired_capacity  = 1
  user_data = templatefile("${path.module}/scripts/wordpress.sh", {
    efs_id          = module.efs.efs_id
    access_point    = module.efs.wordpress_access_point_id
    db_address      = module.rds.address
    db_port         = module.rds.port
    db_username     = "Chuks"
    db_password_b64 = base64encode(var.password)
  })

  environment = var.environment
}

module "tooling_asg" {
  source            = "./modules/Asg"
  name              = var.tooling_asg_name
  ami_id            = data.aws_ami.ami.id
  subnet_ids        = module.Networking.subnet_ids
  security_group_id = module.Security_group.webserver_sg_id
  target_group_arns = [module.tooling_int_lb.target_group_arns]
  min_size          = 1
  max_size          = 1
  desired_capacity  = 1
  user_data = templatefile("${path.module}/scripts/tooling.sh", {
    efs_id          = module.efs.efs_id
    access_point    = module.efs.tooling_access_point_id
    db_address      = module.rds.address
    db_port         = module.rds.port
    db_username     = "Chuks"
    db_password_b64 = base64encode(var.password)
  })

  environment = var.environment
}

module "nginx_asg" {
  source            = "./modules/Asg"
  name              = "chuks-nginx"
  ami_id            = data.aws_ami.ami.id
  subnet_ids        = module.Networking.public_subnet_ids
  security_group_id = module.Security_group.nginx_SG_id
  target_group_arns = [module.ext_lb.target_group_arns]
  min_size          = 1
  max_size          = 1
  desired_capacity  = 1
  user_data = templatefile("${path.module}/scripts/nginx.sh", {
    wordpress_upstream = module.wordpress_int_lb.dns_name
    tooling_upstream   = module.tooling_int_lb.dns_name
  })

  environment = var.environment
}

module "bastion_instance" {
  source         = "./modules/Compute"
  ami_id         = data.aws_ami.ami.id
  subnet_id      = module.Networking.public_subnet_ids[0]
  security_group = module.Security_group.bastion_SG_id
  keypair        = var.keypair
  instance_type  = var.bastion_instance_type
  environment    = var.environment
}

