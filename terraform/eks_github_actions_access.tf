# GitHub Actions assumes eks_ecr_admin role → aws eks get-token uses that role.
# Without an EKS access entry + policy association, the Kubernetes API returns:
#   "the server has asked for the client to provide credentials"
# This grants the CI role the same cluster access as AmazonEKSClusterAdminPolicy.

resource "aws_eks_access_entry" "github_actions_ci" {
  cluster_name  = module.eks.cluster_name
  principal_arn = aws_iam_role.eks_ecr_admin.arn
  type          = "STANDARD"

  tags = merge(local.tags, { Name = "${var.prefix}-github-actions-ci" })
}

resource "aws_eks_access_policy_association" "github_actions_ci_admin" {
  cluster_name  = module.eks.cluster_name
  principal_arn = aws_iam_role.eks_ecr_admin.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.github_actions_ci]
}
