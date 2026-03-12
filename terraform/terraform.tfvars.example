# Copy to terraform.tfvars — Terraform only applies what is HERE (not .example).
# If you already have terraform.tfvars, merge the blocks below or replace values.

region             = "eu-west-2"
prefix             = "txodds-app01-uat01"
vpc_cidr           = "172.31.0.0/16"
cluster_version    = "1.29"

# --- Cost-saving node group (change requires terraform apply) ---
node_instance_type = "t3.small"     # was t3.medium — smaller/cheaper for UAT
node_min_size      = 1              # was 2 — fewer nodes when idle
node_desired_size  = 1
node_max_size      = 2              # was 3 — cap scale-out
node_capacity_type = "SPOT"         # was implicit ON_DEMAND — large $ save; can interrupt

# IAM / CI-CD
github_owner        = "lukehkg"
github_repo         = "txodds-k8-uat01"
ecr_repository_name = "ip-viewer"

# EKS access for Lens — add your ARNs
# cluster_admin_principal_arns = [ "arn:aws:iam::ACCOUNT:user/you" ]
