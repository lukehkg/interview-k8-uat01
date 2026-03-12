# GitHub Actions OIDC — required before the eks_ecr_admin role can be assumed.
# Error without this: "No OpenIDConnect provider found ... token.actions.githubusercontent.com"
#
# If the provider already exists (created manually), run:
#   terraform import aws_iam_openid_connect_provider.github_actions arn:aws:iam::ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com

resource "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com",
  ]

  # GitHub’s OIDC thumbprints (root CA). AWS may require both for rotation.
  # Ref: https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd",
  ]

  tags = merge(local.tags, { Name = "${var.prefix}-github-oidc" })
}
