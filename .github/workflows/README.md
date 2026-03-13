# GitHub Actions workflows

| Workflow | Trigger | Purpose |
|----------|---------|---------|
| **Build and Deploy to AWS EKS (all from deploy-blue-green/)** | Push when **only** `deploy-blue-green/**` changes (not app.py), or manual | Build image, apply all of `deploy-blue-green/`. |
| **Deploy ip-viewer** | **Manual only** | Build and deploy ip-viewer (`deploy-blue-green/services/ip-viewer`). |
| **Deploy ip-viewer (blue-green)** | Push when **app.py**, Dockerfile, requirements.txt, or `deploy-blue-green/services/ip-viewer/**` changes, or manual | **Single workflow** for app changes: full blue-green deploy. |
| **Deploy api-jwt-demo** | Manual | Apply `api-jwt-demo/k8s` (no image build). |
| **Deploy k8s-dashboard** | Manual | Apply `kubernetes-addons/k8s-dashboard`. |
| **Deploy argocd** | Manual | Apply `kubernetes-addons/argocd`. |
| **Cleanup service on EKS** | Manual (choose service) | Fully remove one service: delete Ingress/ALB, namespace, fix stuck Terminating. |
| **CI** | PR / push to non-main | Docker build + Python check for ip-viewer. |

**Secrets:** `AWS_GITHUB_ROLE_ARN`, `AWS_LBC_ROLE_ARN` (for workflows that install ALB controller).

**Manual run:** GitHub → Actions → select workflow → Run workflow.
