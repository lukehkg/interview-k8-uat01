# IAM for AWS Load Balancer Controller (single ALB owned by Ingress)
# After apply: set GitHub secret AWS_LBC_ROLE_ARN to the output value, or pass to helm.

data "aws_iam_policy_document" "alb_controller_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:kube-system:aws-load-balancer-controller"]
    }
    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "alb_controller" {
  name               = "${var.prefix}-aws-lbc"
  assume_role_policy = data.aws_iam_policy_document.alb_controller_assume.json
  tags               = merge(local.tags, { Name = "${var.prefix}-aws-lbc" })
}

resource "aws_iam_role_policy" "alb_controller" {
  name   = "${var.prefix}-aws-lbc-policy"
  role   = aws_iam_role.alb_controller.id
  policy = file("${path.module}/iam_policy_alb_controller.json")
}

output "alb_controller_role_arn" {
  value       = aws_iam_role.alb_controller.arn
  description = "IRSA role for AWS Load Balancer Controller; set AWS_LBC_ROLE_ARN in GitHub Actions"
}
