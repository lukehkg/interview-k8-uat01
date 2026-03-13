# GitHub Actions workflows

| Workflow | Trigger | Purpose |
|----------|---------|---------|
| **Build and Deploy to AWS EKS (all from deploy-blue-green/)** | Push to `main` (when `deploy-blue-green/` or ip-viewer app changes), or manual | Build ip-viewer image, push to ECR, apply `deploy-blue-green/` (all services, e.g. ip-viewer). |
| **Deploy ip-viewer** | Push (when ip-viewer or deploy-blue-green paths change) or manual | Build and deploy ip-viewer only (`deploy-blue-green/services/ip-viewer`). |
| **Deploy ip-viewer (blue-green)** | Push (when app or `deploy-blue-green/` ip-viewer changes) or manual | Full blue-green: build image, apply manifests, deploy to inactive slot, switch traffic, scale down old slot. Uses `deploy-blue-green/services/ip-viewer/` YAML. |
| **Deploy api-jwt-demo** | Manual | Apply `api-jwt-demo/k8s` (no image build). |
| **Deploy k8s-dashboard** | Manual | Apply `kubernetes-addons/k8s-dashboard`. |
| **Deploy argocd** | Manual | Apply `kubernetes-addons/argocd`. |
| **Cleanup service on EKS** | Manual (choose service) | Fully remove one service: delete Ingress/ALB, namespace, fix stuck Terminating. |
| **CI** | PR / push to non-main | Docker build + Python check for ip-viewer. |

**Secrets:** `AWS_GITHUB_ROLE_ARN`, `AWS_LBC_ROLE_ARN` (for workflows that install ALB controller).

**Manual run:** GitHub → Actions → select workflow → Run workflow.
