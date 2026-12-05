output "key_id" {
  value = aws_kms_key.chuks_kms.key_id
}

output "key_alias" {
  value = aws_kms_alias.chuks_alias.name
}

output "db_id" {
  value = aws_db_instance.chuks_db.id
}

output "key_arn" {
  value = aws_kms_key.chuks_kms.arn
}

output "address" {
  value = aws_db_instance.chuks_db.address
}

output "endpoint" {
  value = aws_db_instance.chuks_db.endpoint
}

output "port" {
  value = aws_db_instance.chuks_db.port
}