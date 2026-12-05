aws_region              = "eu-north-1"
bucket_name             = "chuks-bucket-new"
vpc_cidr                = "172.16.10.0/24"
availability_zone_count = 2

nginx_ingress = [80]
data          = ["3306"]
efs           = [2049]
ext_ingress   = [80, 443]


rds      = "mysql"
rds_port = 3306
efs_name = "chuks-efs"

internal            = true
internals           = false
alb_type            = "application"
keypair             = "pro18"
bastion_admin_cidrs = ["102.89.82.194/32"]
