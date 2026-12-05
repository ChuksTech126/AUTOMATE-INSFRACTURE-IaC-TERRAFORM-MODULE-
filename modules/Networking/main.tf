#====================================================================================================
#                     THE VPC, PUBLIC SUBNET AND ITS INGREDIENTS 
#====================================================================================================

resource "aws_vpc" "chuks_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  tags = {
    Name = "${var.environment} - chuks-vpc"
  }
}
data "aws_availability_zones" "available_zone" {
  state = "available"
}

resource "aws_subnet" "public_subnets" {
  vpc_id                  = aws_vpc.chuks_vpc.id
  count                   = var.availability_zone_count
  map_public_ip_on_launch = true
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index)
  availability_zone       = data.aws_availability_zones.available_zone.names[count.index]
  tags = {
    Name = "${var.environment} - chuks-public-subnet ${count.index + 1}"
  }
}

resource "aws_internet_gateway" "int_gateway" {
  tags = {
    Name = "${var.environment} - chuks-int-gateway"
  }
  vpc_id = aws_vpc.chuks_vpc.id
}

resource "aws_route_table" "Route_Table" {
  vpc_id = aws_vpc.chuks_vpc.id

  route {
    gateway_id = aws_internet_gateway.int_gateway.id
    cidr_block = "0.0.0.0/0"
  }
}

resource "aws_route_table_association" "subnet_associated_01" {
  subnet_id      = aws_subnet.public_subnets[count.index].id
  count          = var.availability_zone_count
  route_table_id = aws_route_table.Route_Table.id
}

#==========================================================================================================
#                               THE PRIVATE SUBNET AND ITS INGREDIENTS
#==========================================================================================================
resource "aws_subnet" "private_subnets" {
  vpc_id            = aws_vpc.chuks_vpc.id
  count             = var.availability_zone_count
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, count.index + var.availability_zone_count)
  availability_zone = data.aws_availability_zones.available_zone.names[count.index]
  tags = {
    Name = "${var.environment} - chuks_private_subnet ${count.index + 1}"
  }
}

resource "aws_nat_gateway" "NT_gateway" {
  depends_on    = [aws_internet_gateway.int_gateway]
  allocation_id = aws_eip.eip_01.id
  subnet_id     = aws_subnet.public_subnets[0].id
}

resource "aws_eip" "eip_01" {
  domain     = "vpc"
  depends_on = [aws_internet_gateway.int_gateway]
  tags = {
    Name = "${var.environment} - eip-01"
  }
}

resource "aws_route_table" "Route_Table_02" {
  vpc_id = aws_vpc.chuks_vpc.id

  route {
    nat_gateway_id = aws_nat_gateway.NT_gateway.id
    cidr_block     = "0.0.0.0/0"
  }
}

resource "aws_route_table_association" "subnet_associated_02" {
  subnet_id      = aws_subnet.private_subnets[count.index].id
  count          = var.availability_zone_count
  route_table_id = aws_route_table.Route_Table_02.id
}