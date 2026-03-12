# api-jwt-demo — Kubernetes

## One command

From **TXODDS** root:

```bash
kubectl apply -k apps/api-jwt-demo/k8s
```

From this directory:

```bash
kubectl apply -k .
```

## Order

`kustomization.yaml` applies: Namespace → Deployment → Service (NodePort 30084) → Ingress `api-jwt-demo` → Ingress `api-jwt-demo-paths` (path-based routes on shared ALB group `ip-viewer`).

## Prerequisites

- **ip-viewer** ALB group should exist, or controller will create listener rules when both Ingresses share `alb.ingress.kubernetes.io/group.name: ip-viewer`.
- AWS Load Balancer Controller running in cluster.
