# AWS Three-Tier Infrastructure with Terraform Modules

This project completes the deployment of a scalable AWS environment for WordPress and the StegTechHub tooling application using Terraform root and child modules.

The implementation provides:

- A modular VPC network with public and private subnets
- An internet-facing Application Load Balancer and private application load balancers
- Nginx reverse proxy instances
- WordPress and tooling Auto Scaling Groups
- Shared encrypted Amazon EFS storage
- A private MySQL database on Amazon RDS
- KMS-backed encryption
- ACM TLS certificates and Route 53 DNS
- Security groups that restrict traffic between tiers
- A bastion host with limited SSH access
- Remote, encrypted Terraform state in Amazon S3

## Deployment progression: from default to development

The project was implemented in stages:

1. **Initial deployment in the Terraform `default` workspace**

   The base configuration was applied first using `terraform.tfvars`. This created the initial project-named resources, including `chuks-*` RDS and EFS resources, `ext-lb`, `tooling-int-lb`, `wordpress-int-lb`, and the base WordPress, tooling, and Nginx launch templates and Auto Scaling Groups.

2. **Moving to the `dev` workspace**

   After completing the initial deployment, work moved to an isolated `dev` workspace:

   ```hcl
   terraform workspace new dev
   terraform workspace select dev
   terraform workspace list
   ```

   The development configuration was then applied with both shared and environment-specific values:

   ```hcl
   terraform plan -var-file="terraform.tfvars" -var-file="dev.tfvars"
   terraform apply -var-file="terraform.tfvars" -var-file="dev.tfvars"
   ```

   This created the additional `dev-*` resources shown in the AWS console. The `dev.tfvars` file supplies the development environment name, VPC CIDR override, application bucket name, RDS identifier, KMS alias, and final snapshot identifier.

The completed applications can be reached at:

- `https://wordpress.chuksapp.online`
- `https://tooling.chuksapp.online/login.php`
![The deployed WordPress site](images/wordpress.png)

The WordPress screenshot confirms that `wordpress.chuksapp.online` serves a working WordPress site named `CHUKS_LEARNING_PLATFORM`, including the Blog page and an active “Hello world!” post.

![The deployed tooling login page](images/tooling.png)

The tooling screenshot confirms that `tooling.chuksapp.online/login.php` serves the **StegTechHub Tooling Login** page successfully.

## Architecture

```text
                             Internet
                                |
                         Route 53 / ACM
                                |
                    Internet-facing External ALB
                         (HTTP -> HTTPS)
                                |
                         Nginx instances
                         Public subnets
                         Auto Scaling Group
                                |
                     Internal Application ALB
                         /                \
                        /                  \
           WordPress ASG              Tooling ASG
              Private                     Private
               subnets                    subnets
                  |                          |
                  +----------+---------------+
                             |
                    Shared Amazon EFS
                             |
                      Amazon RDS MySQL
                     (private subnets)

                         Bastion host
                         Public subnet
                     Restricted SSH access
```

### Request flow

1. DNS resolves the application's domain to the external Application Load Balancer.
2. HTTP requests are redirected to HTTPS by the external ALB.
3. ACM provides the TLS certificate.
4. The ALB sends traffic to Nginx instances in the public subnets.
5. Nginx routes `/wordpress/` to the WordPress internal load balancer and `/tooling/` to the tooling internal load balancer.
6. WordPress and tooling instances run in private subnets behind internal ALBs.
7. The applications share persistent files through EFS access points.
8. Both applications connect to a private RDS MySQL database.
9. The bastion host provides controlled SSH access to the private network.

## AWS Resources

| Service | Purpose |
|---|---|
| VPC | Isolated network for the complete application stack |
| Public subnets | Internet-facing Nginx instances and bastion host |
| Private subnets | WordPress, tooling, RDS, and internal load balancers |
| Internet Gateway | Provides internet access to public subnets |
| NAT Gateway | Provides outbound internet access for private instances |
| Elastic IP | Public address for the NAT Gateway |
| External ALB | Public entry point with HTTP-to-HTTPS redirection |
| Internal ALBs | Private routing for WordPress and tooling |
| Auto Scaling Groups | Maintains and scales application instances |
| EC2 launch templates | Defines AMI, instance type, security groups, and bootstrap scripts |
| Amazon EFS | Shared persistent application storage |
| EFS access points | Separates WordPress and tooling paths and POSIX permissions |
| Amazon RDS MySQL | Application database |
| KMS | Encrypts RDS and EFS resources |
| ACM | Provides the public TLS certificate |
| Route 53 | Hosts DNS records and ACM validation records |
| Security groups | Enforce least-privilege network traffic |
| S3 | Stores the application artifact bucket and Terraform state |

## Repository layout

```text
.
|-- Main.tf                 # Root module composition and S3 bucket
|-- acm.tf                  # ACM certificate and DNS validation
|-- backends.tf             # Terraform and S3 backend configuration
|-- data.tf                 # Amazon Linux AMI and public hosted-zone lookups
|-- dev.tfvars              # Development environment overrides
|-- terraform.tfvars        # Common infrastructure values
|-- variables.tf            # Root input variables
|-- outputs.tf              # Exported Terraform values
|-- providers.tf            # AWS provider and default tags
|-- modules/
|   |-- Networking/         # VPC, subnets, routing, NAT, and EIP
|   |-- Security_group/     # Tier-specific security groups
|   |-- Rds/                # KMS key and private MySQL database
|   |-- Efs/                # Encrypted file system and access points
|   |-- Alb/                # Public/internal ALBs, listeners, targets, DNS
|   |-- Asg/                # Launch templates, ASGs, and CPU scaling
|   `-- Compute/            # Bastion EC2 instance
|-- scripts/
|   |-- nginx.sh            # Nginx reverse-proxy bootstrap
|   |-- wordpress.sh        # WordPress and EFS bootstrap
|   |-- tooling.sh          # Tooling application bootstrap
|   `-- bastion.sh          # Bastion software bootstrap
`-- images/                 # AWS console screenshots
```

## Module breakdown

### Networking

The networking module creates:

- A VPC with DNS support and hostnames
- One public and one private subnet for each availability zone
- An Internet Gateway for public traffic
- A NAT Gateway for private outbound traffic
- Separate public and private route tables

The default VPC CIDR is `172.16.10.0/24`. Terraform divides it into public subnets first, then private subnets.

![The Elastic IP allocations created for the infrastructure](images/Eip.png)

The EC2 Elastic IPs page confirms six public IPv4 allocations. The console includes an allocated address named `eip-01` and a development NAT address named `dev-eip-01`, among the project and manually allocated addresses. The Elastic IP used by the NAT Gateway gives private subnet instances outbound internet access without assigning public addresses to every application instance.

![Terraform workspace selection for the development environment](images/dev-switch.png)

The Terraform CLI shows the `dev` workspace being selected with `terraform workspace list` and `terraform workspace select dev`. This is the environment used for the development configuration and its `dev-` named AWS resources.

### Security groups

The security-group module creates network boundaries for:

| Security group | Allowed access |
|---|---|
| External ALB | HTTP and HTTPS from the internet |
| Nginx | HTTP from the external ALB |
| Internal ALBs | Application HTTP traffic from Nginx |
| Web servers | HTTP traffic from internal ALBs |
| RDS | MySQL traffic only from web servers |
| EFS | NFS traffic only from web servers |
| Bastion | SSH only from configured administrator CIDRs |

Always replace example administrator CIDRs with the public IP address of the machine used to access the bastion.

![The security groups deployed in the development VPC](images/sg.png)

The screenshot lists 27 security groups and confirms the seven project-specific groups: `nginx-SG`, `webserver-SG`, `ext-SG`, `dev-efs_sg`, `dev-bastion-sg-name`, `data_sg`, `dev-nginx-sg-name`, `dev-int_lb_SG`, `dev-ext-sg-name`, and `dev-efs_sg`. The names show that both public-facing and private tier boundaries were created. Traffic is segmented through the external ALB, Nginx, internal ALBs, web servers, RDS, EFS, and bastion host.

### RDS

The RDS module provisions:

- MySQL 8.4
- `db.t3.micro`
- 20 GB GP3 storage
- Storage encryption
- A customer-managed KMS key
- Private placement in database subnets
- A database subnet group
- Database access restricted to the web-server security group

![The MySQL databases deployed for the project](images/db.png)

The RDS console shows two database instances with `Available` status: `chuks-db-identifier` and `dev-chuks-db-identifier`, both using MySQL. Both are instance roles and use the MySQL engine in `eu-north-1a`. This confirms that the root database configuration and the development overrides both resolve to deployable RDS resources.

![The customer-managed KMS keys and aliases](images/kms.png)

The KMS console confirms 13 customer-managed keys, including the `terraform_key` alias and the `dev-terraform-key` alias. The listed keys are enabled symmetric keys used for encryption. They support the encrypted RDS and EFS resources created by the project.

### EFS

EFS provides shared application storage across instances and availability zones. Separate access points are created for:

- `/wordpress` - owned by UID/GID `1000`
- `/tooling` - owned by UID/GID `1001`

Both mount targets and access points support secure, persistent deployment across replacement EC2 instances.

![The Amazon EFS filesystems deployed for the project](images/efs.png)

The EFS console shows two encrypted filesystems:

- `dev-chuks-efs` with file-system ID `fs-005dfb7ce65167739`
- `chuks-efs` with file-system ID `fs-001fb88f39ecc5`

Each filesystem reports 125.40 MiB in Standard storage and 0 bytes in Infrequent Access storage. These filesystems provide persistent, encrypted shared storage for application access points.

### Load balancers

The project creates:

- One internet-facing external ALB
- One internal ALB for WordPress
- One internal ALB for tooling
- One target group and listener for each application tier

The external ALB redirects port 80 traffic to HTTPS. The HTTPS listener uses an ACM certificate. Internal ALBs route traffic only from Nginx.

![The external and internal Application Load Balancers](images/load-balancers.png)

The load-balancer console shows six active application load balancers:

- `ext-lb` - internet-facing
- `tooling-int-lb` - internal
- `wordpress-int-lb` - internal
- `dev-ext-lb` - internet-facing
- `dev-tooling-int-lb` - internal
- `dev-wordpress-int-lb` - internal

This confirms that the external entry point and both private application tiers exist for the root and development deployments.

![The HTTP target groups for each load balancer](images/tg.png)

The target-group console shows six HTTP target groups on port 80. It includes `dev-ext-lb-tg`, `dev-tooling-int-lb-tg`, `dev-wordpress-int-lb-tg`, `ext-lb-tg`, `tooling-int-lb-tg`, and `wordpress-int-lb-tg`. These groups connect the ALBs to the Nginx, tooling, and WordPress instances.

### Auto Scaling

Every application tier uses a launch template and an Auto Scaling Group:

- Amazon Linux 2023 AMI discovered automatically
- IMDSv2 required
- A target tracking CPU policy set to 60 percent
- ELB health checks when attached to a target group
- 300-second health-check grace period

The current `terraform.tfvars` example deploys one desired instance per ASG.

![The EC2 launch templates used to create application instances](images/lt.png)

The launch-template console shows 10 templates, including:

- `chuks-nginx`
- `chuks-wordpress`
- `dev-chuks-nginx`
- `dev-chuks-tooling`
- `dev-chuks-wordpress`
- `dev-chuks-bastion`

These templates preserve the AMI, instance type, security group, and user-data configuration used when EC2 instances are launched or replaced.

![Running EC2 instances across the deployed tiers](images/servers.png)

The EC2 console lists eight running instances. All visible project instances have `Running` status and pass all 3/3 instance status checks. The deployed hosts include the bastion server, tooling, Nginx, WordPress, development Nginx, development tooling, development WordPress, and development bastion tiers.

The screenshot also confirms `t3.micro` instances and availability in `eu-north-1a`/`eu-north-1b`.

![The Auto Scaling Groups maintaining desired capacity](images/asg.png)

The Auto Scaling Groups page shows six groups:

- `dev-chuks-tooling`
- `dev-chuks-wordpress`
- `dev-chuks-nginx`
- `chuks-tooling`
- `chuks-wordpress`
- `chuks-nginx`

Every group is at its desired capacity of one instance and reports a healthy instance in the screenshot. The ASGs can replace unhealthy instances and scale from their configured launch templates.

## Prerequisites

You need the following before deploying:

1. **Terraform 1.14.x**
2. **AWS CLI**, configured with credentials that can create the resources in this project
3. **AWS account permissions** for EC2, VPC, ELB, ASG, RDS, EFS, KMS, ACM, Route 53, IAM, and S3
4. An EC2 key pair in the selected AWS region
5. A public Route 53 hosted zone for `chuksapp.online`
6. A pre-created S3 backend bucket named `chuks-bucket-new`
7. A database password
8. Network access to the AWS region and GitHub scripts needed during bootstrapping

Confirm your AWS identity and region:

```bash
aws sts get-caller-identity
aws configure get region
```

### Required AWS setup

#### EC2 key pair

Create or select an EC2 key pair. The default configuration references `pro18`
On Linux/macOS, restrict the private key permissions:

```bash
chmod 400 pro18.pem
```
On Windows, keep the downloaded key file in a secure location.

#### Route 53 hosted zone

The project looks up `chuksapp.online` as a public hosted zone. It must already exist in Route 53 and its nameservers must be configured with the domain registrar.

#### S3 backend bucket

The backend uses `chuks-bucket-new` with native S3 state locking and server-side encryption:

```bash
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
```

> The backend bucket must exist before `terraform init`. The bucket created by `Main.tf` is a separate application bucket and is not the state-backend bucket.

## Configuration

The configuration is split across `terraform.tfvars` and `dev.tfvars`.

`terraform.tfvars` contains shared values such as the region, CIDR, subnets, ports, key pair, and load-balancer settings.

`dev.tfvars` contains environment-specific values:

- Development environment name
- Development VPC override
- Development application bucket name
- Development RDS identifier
- Development KMS alias
- Development final snapshot identifier

Because the root module requires a database password, supply it outside version control:

### Bash / macOS / Linux

```bash
read -s -p "RDS password: " TF_VAR_password
echo
export TF_VAR_password
```

### Windows PowerShell

```powershell
$env:TF_VAR_password = Read-Host "RDS password"
```

Do not commit the password to `terraform.tfvars` or `.tfvars` files.

Before applying, also ensure the bastion administrator CIDR is yours:

```hcl
bastion_admin_cidrs = ["MY_PUBLIC_IP/32"]
```

## Deployment

Initialize Terraform and download the AWS provider and module dependencies:

```bash
terraform init
```

![Terraform initialization and backend migration](images/init-migrate.png)


Validate formatting and configuration:

```bash
terraform fmt -recursive
terraform validate
```

![Terraform formatting and validation output](images/validate.png)

Preview the development infrastructure:

```bash
terraform plan -var-file="terraform.tfvars" -var-file="dev.tfvars"
```
![Terraform development infrastructure plan](images/PLAN.png)

Deploy it:

```bash
terraform apply -var-file="terraform.tfvars" -var-file="dev.tfvars"
```
![Terraform development infrastructure apply](images/default.png)

The `dev.tfvars` file contains `bucket_name = "chuks-pbl-dev-20261205"`, so the S3 application bucket differs from the backend bucket.

### Deployment order

Terraform uses module dependencies and resource references to create the environment in this order:

1. VPC and networking
2. Security groups
3. RDS, KMS, and database subnet group
4. EFS and access points
5. ACM certificate and Route 53 validation
6. Internal and external load balancers
7. Launch templates and Auto Scaling Groups
8. Bastion instance
9. S3 artifact bucket

Instance bootstrap scripts configure packages and application state after EC2 starts.

## Bootstrap behavior

### Nginx

The Nginx bootstrap script:

- Updates Amazon Linux
- Installs Nginx
- Creates an internal reverse proxy
- Adds a `/healthz` endpoint
- Routes `/wordpress/` and `/tooling/`
- Enables and starts Nginx

The external load balancer health check uses `/healthz`.

The Nginx instances run in the public subnets and act as the controlled entry point between the internet-facing ALB and the private application ALBs.

### WordPress

The WordPress bootstrap script:

- Installs Apache, PHP, MariaDB clients, and EFS utilities
- Mounts the EFS `/wordpress` access point
- Creates the `wordpress` database
- Downloads the latest WordPress release
- Creates `wp-config.php` using the RDS address and password
- Starts Apache and PHP-FPM

The password is passed into the EC2 user data as base64, although base64 is encoding rather than encryption. In production, use AWS Systems Manager Parameter Store or AWS Secrets Manager and least-privilege instance permissions.

![WordPress application deployment](images/wordpress.png)

WordPress instances use the EFS `/wordpress` access point for persistent files and connect to the private RDS database for application data.

### Tooling

The tooling bootstrap script:

- Mounts the EFS `/tooling` access point
- Clones or updates the tooling repository
- Configures Apache to read database environment variables
- Creates the `tooling` database and `users` table
- Starts Apache and PHP-FPM

The repository URL is currently hard-coded in `tooling.sh`. Update it before deployment if you use a different application source.

![Tooling application deployment](images/tooling.png)

The tooling instances mount the separate `/tooling` EFS access point, then read the private database endpoint and credentials supplied through Apache environment variables.

### Bastion

The bastion bootstrap script installs Git and Ansible. SSH access is restricted by `bastion_admin_cidrs`.

## DNS and TLS

The ACM module:

- Requests a certificate for `chuksapp.online`
- Requests a wildcard certificate for `*.chuksapp.online`
- Creates DNS validation records in Route 53
- Waits for certificate validation

The external ALB module creates DNS alias records for:

- `dev-tooling.chuksapp.online`
- `dev-wordpress.chuksapp.online`

The `Nginx` script also contains a hard-coded virtual host for `tooling.chuksapp.online`. Align the Nginx `server_name` and the ALB subdomain values before relying on custom hostnames.

## State management

Terraform state is configured with:

- S3 backend in `eu-north-1`
- State key `terraform.tfstate`
- Native S3 state locking
- AES256 encryption

Never delete the state file or edit it manually. Use team-safe workflows such as remote state, state locking, CI/CD approval gates, and restricted S3 permissions.

Useful state commands:

```bash
terraform state list
terraform state show module.rds.aws_db_instance.chuks_db
terraform output
```

## Outputs

The root module outputs IDs and references for resources such as:

- S3 bucket ARN
- VPC ID
- Security-group IDs
- RDS database ID
- Bastion details
- Latest AMI ID
- Route 53 hosted-zone ID

Display outputs after deployment:

```bash
terraform output
```

## Verification

The console and application screenshots confirm the following outcomes:

- Eight EC2 instances are running, and each visible project instance passes 3/3 status checks.
- Six Auto Scaling Groups maintain their configured desired capacity of one instance.
- Six load balancers are active: three named for the base deployment and three named for the development deployment.
- Six HTTP target groups exist on port 80.
- Ten launch templates provide instance configuration for the application tiers.
- Two RDS database instances report `Available`.
- Two EFS filesystems report `Encrypted`.
- The development Terraform workspace is active.
- WordPress loads successfully at `wordpress.chuksapp.online`.
- Tooling loads successfully at `tooling.chuksapp.online/login.php`.
- The WordPress site and tooling login are accessible through deployed infrastructure rather than local development servers.

Use these additional AWS and browser checks after deployment:

1. Open the external ALB DNS name or configured domain in a browser.
2. Confirm HTTP redirects to HTTPS.
3. Confirm the ACM certificate is valid.
4. Visit `/wordpress/`.
5. Visit `/tooling/`.
6. Check `/healthz` for a plain-text `ok` response.
7. Confirm WordPress and tooling instances appear in their target groups as healthy.
8. Confirm RDS is private and not publicly accessible.
9. Confirm EFS mount targets exist in private subnets.

## Cleanup

Destroy the development environment when it is no longer needed:

```bash
terraform destroy -var-file="terraform.tfvars" -var-file="dev.tfvars"
```

Before destroying, review the plan and consider that RDS:

- Has `deletion_protection = false`
- Creates a final snapshot when deleted
- Uses `skip_final_snapshot = false`

The Terraform S3 backend bucket and Route 53 hosted zone are not destroyed by this stack unless managed separately. They must be cleaned up or retained intentionally.

## Security considerations

- Restrict bastion SSH access to a known public IP or corporate network.
- Store database credentials in Secrets Manager or Parameter Store for a production deployment.
- Rotate the RDS password and KMS keys according to organizational policy.
- Use private subnets for application and database instances.
- Keep EFS and RDS security groups limited to application traffic.
- Enable CloudTrail and infrastructure logging.
- Replace self-managed application secrets and bootstrap credentials with IAM roles and secret references.
- Use remote CI/CD service credentials instead of local AWS access keys.
- Review S3 bucket policies and public-access settings regularly.

## Troubleshooting

### `bucket` does not exist during init

Create `chuks-bucket-new` before initializing Terraform, or update `backends.tf` to a bucket you control.

### Route 53 hosted zone not found

Verify that `chuksapp.online` is a public hosted zone in the active AWS account.

### ACM certificate is not issued

Confirm the hosted zone nameservers point to the correct Route 53 delegation and wait for DNS validation.

### Instances fail EFS mounts

Verify the security groups allow TCP 2049 from web servers and that private subnets have route access to the mount targets.

### WordPress or tooling is unhealthy

Inspect Apache/PHP logs through the bastion or AWS Session Manager:

```bash
sudo journalctl -u httpd
sudo systemctl status httpd
sudo systemctl status php-fpm
sudo tail -n 100 /var/log/httpd/error_log
```

### RDS connection fails

Confirm:

- The database security group allows TCP 3306 from the web-server security group
- The RDS endpoint and port are passed by Terraform
- The RDS username and password are correct
- Private DNS and routing are available

## Learning outcomes

This project demonstrates how to:

- Split Terraform infrastructure into reusable modules
- Use variables and environment-specific `.tfvars` files
- Create public and private AWS networks
- Control traffic with security groups
- Use NAT and Internet Gateways correctly
- Deploy applications with launch templates and Auto Scaling
- Place load balancers and targets across availability zones
- Mount shared storage with EFS access points
- Encrypt databases and filesystems with KMS
- Manage DNS and certificates with Route 53 and ACM
- Store Terraform state remotely and lock deployments
- Bootstrap EC2 servers with shell scripts
