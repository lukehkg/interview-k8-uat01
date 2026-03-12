IP Viewer (Flask) - Docker + AWS EKS Deploy
===========================================

Repo: https://github.com/lukehkg/txodds-k8-uat01

What this is
------------
Small Python Flask web app that displays the requesting client IP address.
Uses X-Forwarded-For when behind proxies/load balancers.

Files
-----
- app.py                    Flask app (GET / returns HTML; JSON if Accept: application/json)
- requirements.txt          Python dependencies (Flask + gunicorn)
- Dockerfile                Container image (gunicorn on port 5000)
- k8s-*.yaml                Namespace, Deployment, ClusterIP Service, Ingress (single ALB), HPA, PDB
- .github/workflows/deploy-eks.yml   Full deploy on push to main/master
- .github/workflows/ci.yml           PR / non-main branch: Docker build only
- terraform/                VPC + EKS + IAM for GitHub OIDC + LB controller IRSA
- GITHUB_SETUP.md           Connect git remote + secrets + Terraform vars for this repo

Run locally
-----------
pip install -r requirements.txt
python app.py   -> http://localhost:5000

Docker
------
docker build -t ip-viewer .
docker run --rm -p 5000:5000 ip-viewer

GitHub Actions -> ECR -> EKS
----------------------------
See GITHUB_SETUP.md for:
- git remote https://github.com/lukehkg/txodds-k8-uat01
- terraform.tfvars: github_owner = "lukehkg", github_repo = "txodds-k8-uat01"
- Secrets: AWS_GITHUB_ROLE_ARN, AWS_LBC_ROLE_ARN

Workflows run on push to main/master (deploy) or on PR (CI build only).

Notes
-----
- Ingress + AWS Load Balancer Controller = one ALB (no Service LoadBalancer).
- terraform/EKS_ACCESS_LENS.md — add IAM ARNs for Lens/FreeLens cluster admin.


First test deploy 12 Mar 2026
