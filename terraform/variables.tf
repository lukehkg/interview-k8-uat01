variable "region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "eu-west-2"
}

variable "prefix" {
  description = "Resource name prefix (applied to all resources)"
  type        = string
  default     = "txodds-app01-uat01"
}

variable "vpc_cidr" {
  description = "VPC CIDR (default AWS-style 172.31.0.0/16)"
  type        = string
  default     = "172.31.0.0/16"
}

variable "cluster_version" {
  description = "EKS Kubernetes version"
  type        = string
  default     = "1.29"
}

variable "github_owner" {
  description = "GitHub organization/user that owns the repo used for CI/CD"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name used for CI/CD"
  type        = string
}

variable "ecr_repository_name" {
  description = "ECR repository name for the application image"
  type        = string
  default     = "ip-viewer"
}

variable "node_instance_type" {
  description = "EKS node group EC2 instance type"
  type        = string
  default     = "t3.medium"
}

variable "node_desired_size" {
  description = "EKS node group desired size"
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "EKS node group minimum size"
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "EKS node group maximum size"
  type        = number
  default     = 3
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT — SPOT saves cost; instances can be interrupted"
  type        = string
  default     = "ON_DEMAND"
}

# -----------------------------------------------------------------------------
# EKS access for humans (Lens / FreeLens / kubectl)
# -----------------------------------------------------------------------------
# FreeLens uses the same kubeconfig as kubectl: AWS CLI + IAM identity must have
# eks:DescribeCluster + eks:AccessKubernetesApi AND an EKS access entry with a
# cluster access policy. Add IAM user or role ARNs below.
# -----------------------------------------------------------------------------

variable "enable_cluster_creator_admin_permissions" {
  description = "If true, the IAM identity that runs Terraform gets cluster admin via EKS access entry"
  type        = bool
  default     = true
}

variable "cluster_admin_principal_arns" {
  description = "IAM user or role ARNs that should have cluster admin (full manage in Lens/kubectl)"
  type        = list(string)
  default     = []
}

variable "cluster_edit_principal_arns" {
  description = "IAM user or role ARNs with edit (deploy workloads) but not cluster-admin"
  type        = list(string)
  default     = []
}

variable "cluster_view_principal_arns" {
  description = "IAM user or role ARNs with read-only cluster view"
  type        = list(string)
  default     = []
}
