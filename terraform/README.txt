Terraform - txodds-app01-uat01 (VPC + NAT + ALB + EKS)
=====================================================

Creates:
- 1x VPC (default: 172.31.0.0/16)
- 2x Public subnets (for NAT Gateway + ALB)
- 2x Private subnets (for EKS)
- 1x Internet Gateway
- 1x NAT Gateway (shared by both private subnets)
- 1x Internet-facing Application Load Balancer (HTTP 80, fixed "OK" response)
- 1x EKS cluster + managed node group (in private subnets)

Important notes:
- The VPC is a /16 by default. It is split into four equal subnets so we can fit:
  2 public + 2 private subnets within the VPC CIDR.
- Subnets are tagged for Kubernetes so EKS can create AWS LoadBalancers.
- IAM roles required for EKS are created/managed by the EKS Terraform module.

How to use
----------
1) Copy example variables file:
   - Copy terraform.tfvars.example -> terraform.tfvars
   - Edit region/prefix/vpc_cidr if needed

2) Init and apply:
   terraform init
   terraform apply

3) After apply:
   - Outputs include: VPC ID, subnet IDs, ALB DNS name, EKS cluster name/endpoint

