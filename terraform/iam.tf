data "aws_caller_identity" "current" {}

locals {
  iam_role_name_admin = "${var.prefix}-eks-ecr-admin-role"
  iam_policy_name_admin = "${var.prefix}-eks-ecr-admin-policy"
}

data "aws_iam_policy_document" "github_oidc_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/token.actions.githubusercontent.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Restrict to your GitHub repo/branch if desired; by default allow any repo under the org.
    # Update this if you want stricter constraints.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [
        "repo:${var.github_owner}/${var.github_repo}:ref:refs/heads/*",
      ]
    }
  }
}

data "aws_iam_policy_document" "eks_ecr_admin" {
  # ECR: full management for the given repository
  statement {
    sid = "EcrRepoManagement"

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchDeleteImage",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:CreateRepository",
      "ecr:DeleteRepository",
      "ecr:DeleteRepositoryPolicy",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetAuthorizationToken",
      "ecr:GetDownloadUrlForLayer",
      "ecr:GetLifecyclePolicy",
      "ecr:GetRepositoryPolicy",
      "ecr:InitiateLayerUpload",
      "ecr:ListImages",
      "ecr:PutImage",
      "ecr:PutLifecyclePolicy",
      "ecr:SetRepositoryPolicy",
      "ecr:UploadLayerPart",
    ]

    resources = [
      "arn:aws:ecr:${var.region}:${data.aws_caller_identity.current.account_id}:repository/${var.ecr_repository_name}",
    ]
  }

  # ECR: token & registry-level calls
  statement {
    sid = "EcrRegistry"

    actions = [
      "ecr:GetAuthorizationToken",
      "ecr:DescribeRegistry",
      "ecr:GetRegistryPolicy",
    ]

    resources = ["*"]
  }

  # EKS: manage the specific cluster created by this Terraform
  statement {
    sid = "EksClusterManagement"

    actions = [
      "eks:DescribeCluster",
      "eks:ListClusters",
      "eks:UpdateClusterConfig",
      "eks:UpdateClusterVersion",
      "eks:DescribeNodegroup",
      "eks:ListNodegroups",
      "eks:CreateNodegroup",
      "eks:UpdateNodegroupConfig",
      "eks:UpdateNodegroupVersion",
      "eks:DeleteNodegroup",
    ]

    resources = [
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:cluster/${module.eks.cluster_name}",
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:nodegroup/${module.eks.cluster_name}/*/*",
    ]
  }

  # EKS: allow auth to Kubernetes API (aws eks update-kubeconfig + kubectl token)
  statement {
    sid = "EksIAMAuth"

    actions = [
      "eks:AccessKubernetesApi",
      "eks:DescribeCluster",
    ]

    resources = [
      "arn:aws:eks:${var.region}:${data.aws_caller_identity.current.account_id}:cluster/${module.eks.cluster_name}",
    ]
  }
}

resource "aws_iam_role" "eks_ecr_admin" {
  name               = local.iam_role_name_admin
  assume_role_policy = data.aws_iam_policy_document.github_oidc_trust.json

  # OIDC provider must exist or AssumeRoleWithWebIdentity fails at runtime
  depends_on = [aws_iam_openid_connect_provider.github_actions]

  tags = {
    Name    = local.iam_role_name_admin
    Project = var.prefix
  }
}

resource "aws_iam_policy" "eks_ecr_admin" {
  name   = local.iam_policy_name_admin
  policy = data.aws_iam_policy_document.eks_ecr_admin.json
}

resource "aws_iam_role_policy_attachment" "eks_ecr_admin_attach" {
  role       = aws_iam_role.eks_ecr_admin.name
  policy_arn = aws_iam_policy.eks_ecr_admin.arn
}

