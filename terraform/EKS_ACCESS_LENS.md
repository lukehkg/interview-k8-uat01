# EKS access for Lens / FreeLens and kubectl

Lens and FreeLens connect using **kubeconfig** + **AWS IAM**. You need two things:

1. **IAM permissions** so the AWS CLI can describe the cluster and get a token:
   - `eks:DescribeCluster`
   - `eks:AccessKubernetesApi`
   - (optional) `eks:ListClusters`

2. **EKS access entry** on the cluster for that IAM user or role, with a **cluster access policy** (admin / edit / view).

This repo wires (2) in Terraform via `access_entries` on the EKS module.

---

## Where to add or change admin users

### Option A — Terraform variables (recommended)

Edit **`terraform.tfvars`** (or your var file):

```hcl
# Terraform runner also gets admin if true (default)
enable_cluster_creator_admin_permissions = true

# Add IAM user or role ARNs — full cluster admin (Lens can manage everything)
cluster_admin_principal_arns = [
  "arn:aws:iam::YOUR_ACCOUNT_ID:user/your.name",
  "arn:aws:iam::YOUR_ACCOUNT_ID:role/YourAdminRole",
]
```

Optional lists (same file):

- **`cluster_edit_principal_arns`** — deploy/edit workloads, not full admin.
- **`cluster_view_principal_arns`** — read-only.

Then:

```bash
cd terraform && terraform apply
```

### Option B — Direct edit in `main.tf`

All access entries are built in **`terraform/main.tf`** inside `locals { eks_access_* ... }` and passed into `module "eks"` as `access_entries`.  
To add a one-off entry without variables, merge a static map into `access_entries` in `main.tf`:

```hcl
access_entries = merge(
  local.eks_access_admin,
  local.eks_access_edit,
  local.eks_access_view,
  {
    my_manual_admin = {
      principal_arn = "arn:aws:iam::123456789012:user/backup-admin"
      type          = "STANDARD"
      policy_associations = {
        admin = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = { type = "cluster" }
        }
      }
    }
  },
)
```

### Option C — AWS Console / CLI (no Terraform)

- Console: **EKS → Cluster → Access** → create access entry for the IAM ARN and attach **AmazonEKSClusterAdminPolicy** (or Edit/View).
- CLI: `aws eks create-access-entry` + `aws eks associate-access-policy`.

Terraform will not remove console-created entries unless you import them or they conflict with keys you manage.

---

## IAM policy for humans (if not using admin role)

If someone assumes a role or uses an IAM user that only has console login, attach a policy that allows EKS API auth, for example:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "eks:DescribeCluster",
        "eks:ListClusters",
        "eks:AccessKubernetesApi"
      ],
      "Resource": "arn:aws:eks:REGION:ACCOUNT_ID:cluster/CLUSTER_NAME"
    }
  ]
}
```

Without **access entry** + **policy association**, `kubectl`/`aws eks update-kubeconfig` can still fail with unauthorized against the Kubernetes API.

---

## FreeLens / Lens setup

1. AWS CLI configured with the same IAM identity you added to `cluster_admin_principal_arns`.
2. `aws eks update-kubeconfig --name CLUSTER_NAME --region REGION`
3. In Lens: add cluster from kubeconfig, or point to `~/.kube/config`.

The **GitHub OIDC role** in `iam.tf` (`eks_ecr_admin`) has `eks:AccessKubernetesApi` for CI only; it is **not** assumed by your laptop. Add your user/role ARNs via the variables above for Lens.

---

## Quick reference

| File | Purpose |
|------|--------|
| `terraform/variables.tf` | Declares `cluster_*_principal_arns` and `enable_cluster_creator_admin_permissions` |
| `terraform/main.tf` | Builds `access_entries` and passes them into `module "eks"` |
| `terraform/iam.tf` | CI role for GitHub Actions (ECR + EKS API for deploy), not for Lens |
| `terraform/terraform.tfvars.example` | Copy to `terraform.tfvars` and set your ARNs |
