resource "aws_acm_certificate" "chuksapp" {
  domain_name       = "*.${var.domain_name}"
  validation_method = "DNS"

  subject_alternative_names = [var.domain_name]

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "chuksapp-certificate"
  }
}

resource "aws_route53_record" "chuksapp_certificate_validation" {
  for_each = {
    for dvo in aws_acm_certificate.chuksapp.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value

      type = dvo.resource_record_type
    }
  }

  zone_id         = data.aws_route53_zone.main.zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "chuksapp" {
  certificate_arn         = aws_acm_certificate.chuksapp.arn
  validation_record_fqdns = [for record in aws_route53_record.chuksapp_certificate_validation : record.fqdn]
}

