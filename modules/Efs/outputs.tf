output "efs_arn" {
  value = aws_efs_file_system.chuks_efs.arn
}

output "efs_id" {
  value = aws_efs_file_system.chuks_efs.id
}

output "wordpress_access_point_id" {
  value = aws_efs_access_point.chuks_efs_access_point["wordpress"].id
}

output "tooling_access_point_id" {
  value = aws_efs_access_point.chuks_efs_access_point["tooling"].id
}