provider "aws" {
  region = var.region
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)

  # Split the VPC CIDR into four equal subnets:
  # - 2 public subnets for ALB + NAT GW
  # - 2 private subnets for EKS nodes/pods
  #
  # With vpc_cidr = 172.31.0.0/16 and newbits = 2:
  # - 172.31.0.0/18
  # - 172.31.64.0/18
  # - 172.31.128.0/18
  # - 172.31.192.0/18
  public_subnets  = [cidrsubnet(var.vpc_cidr, 2, 0), cidrsubnet(var.vpc_cidr, 2, 1)]
  private_subnets = [cidrsubnet(var.vpc_cidr, 2, 2), cidrsubnet(var.vpc_cidr, 2, 3)]

  tags = {
    Project = var.prefix
  }
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.prefix}-vpc"
  cidr = var.vpc_cidr

  azs             = local.azs
  public_subnets  = local.public_subnets
  private_subnets = local.private_subnets

  enable_dns_support   = true
  enable_dns_hostnames = true

  enable_nat_gateway     = true
  single_nat_gateway     = true
  one_nat_gateway_per_az = false

  public_subnet_tags = {
    Name                                    = "${var.prefix}-public"
    "kubernetes.io/cluster/${var.prefix}-eks" = "shared"
    "kubernetes.io/role/elb"                = "1"
  }

  private_subnet_tags = {
    Name                                      = "${var.prefix}-private"
    "kubernetes.io/cluster/${var.prefix}-eks" = "shared"
    "kubernetes.io/role/internal-elb"         = "1"
  }

  tags = local.tags
}

# Single ALB is created by AWS Load Balancer Controller from Ingress (k8s-ingress.yaml).
# No standalone ALB here — avoids paying for a second LB from Service type LoadBalancer.

locals {
  # EKS access entries: one block per principal so Lens/FreeLens/kubectl work after
  # `aws eks update-kubeconfig` using that IAM identity.
  eks_access_admin = {
    for idx, arn in var.cluster_admin_principal_arns :
    "admin_${idx}" => {
      principal_arn = arn
      type          = "STANDARD"
      policy_associations = {
        cluster_admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }
  eks_access_edit = {
    for idx, arn in var.cluster_edit_principal_arns :
    "edit_${idx}" => {
      principal_arn = arn
      type          = "STANDARD"
      policy_associations = {
        edit = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }
  eks_access_view = {
    for idx, arn in var.cluster_view_principal_arns :
    "view_${idx}" => {
      principal_arn = arn
      type          = "STANDARD"
      policy_associations = {
        view = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = "${var.prefix}-eks"
  cluster_version = var.cluster_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  cluster_endpoint_public_access = true

  enable_irsa = true

  # Who can use Lens/FreeLens/kubectl against this cluster (EKS access API)
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions
  access_entries = merge(
    local.eks_access_admin,
    local.eks_access_edit,
    local.eks_access_view,
  )

  # metrics-server enables kubectl top and HorizontalPodAutoscaler
  cluster_addons = {
    metrics-server = {
      most_recent = true
    }
  }

  eks_managed_node_groups = {
    default = {
      name           = "${var.prefix}-ng"
      instance_types = [var.node_instance_type]
      capacity_type  = var.node_capacity_type

      min_size     = var.node_min_size
      max_size     = var.node_max_size
      desired_size = var.node_desired_size

      tags = merge(local.tags, { Name = "${var.prefix}-ng" })
    }
  }

  tags = local.tags
}

