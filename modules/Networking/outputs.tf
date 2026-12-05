output "vpc_id" {
  value = aws_vpc.chuks_vpc.id
}

output "vpc_arn" {
  value = aws_vpc.chuks_vpc.arn
}

output "subnet_ids" {
  value = aws_subnet.private_subnets[*].id
}

output "public_subnet_ids" {
  value = aws_subnet.public_subnets[*].id
}