output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "VPC ID"
}

output "public_subnet_ids" {
  value       = module.vpc.public_subnets
  description = "Public subnet IDs (for ALB/NAT)"
}

output "private_subnet_ids" {
  value       = module.vpc.private_subnets
  description = "Private subnet IDs (for EKS)"
}

output "ingress_hostname_hint" {
  value       = "Run: kubectl get ingress -n ip-viewer -o jsonpath='{.items[0].status.loadBalancer.ingress[0].hostname}'"
  description = "ALB DNS is provisioned by AWS LB Controller; get hostname from Ingress status"
}

output "eks_cluster_name" {
  value       = module.eks.cluster_name
  description = "EKS cluster name"
}

output "eks_cluster_endpoint" {
  value       = module.eks.cluster_endpoint
  description = "EKS cluster API endpoint"
}

output "eks_ecr_admin_role_arn" {
  value       = aws_iam_role.eks_ecr_admin.arn
  description = "IAM role ARN for EKS/ECR admin (use as AWS_GITHUB_ROLE_ARN in GitHub Actions)"
}

