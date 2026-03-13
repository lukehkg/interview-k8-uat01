# Deploy layout

**From repo root (TXODDS):** see **[ADMIN-DEPLOY.md](../../ADMIN-DEPLOY.md)** for copy-paste commands per service.

**Ingress shows no ADDRESS?** The cluster must have **IngressClass `alb`** (controller: `ingress.k8s.aws/alb`). It is now included in `deploy/services/ip-viewer/ingressclass-alb.yaml`. If you applied before adding it, run once: `kubectl apply -f deploy/services/ip-viewer/ingressclass-alb.yaml`, then wait 2–5 min or check **EC2 → Load balancers** (region eu-west-2) for the ALB DNS.

## One command — all services

```bash
kubectl apply -k deploy/
```

Uses **Kustomize** (`kustomization.yaml` is the single entry file). Order is preserved per service via each service’s `kustomization.yaml`.

## One service only

```bash
kubectl apply -k deploy/services/ip-viewer
```

## Optional Ingress variants (ip-viewer)

- **Health check on `/health`** (after image exposes it):

  ```bash
  kubectl apply -f deploy/services/ip-viewer/ingress-health.yaml
  ```

- **IP mode + subnets** (if instance mode fails):

  ```bash
  # Edit ingress-ip.yaml — set alb.ingress.kubernetes.io/subnets
  kubectl apply -f deploy/services/ip-viewer/ingress-ip.yaml
  ```

## Add another service

1. `mkdir -p deploy/services/my-app`
2. Add YAMLs: `namespace.yaml`, `deployment.yaml`, `service.yaml`, …
3. `deploy/services/my-app/kustomization.yaml`:

   ```yaml
   apiVersion: kustomize.config.k8s.io/v1beta1
   kind: Kustomization
   resources:
     - namespace.yaml
     - deployment.yaml
     # ...
   ```

4. Append to **`deploy/kustomization.yaml`**:

   ```yaml
   resources:
     - services/ip-viewer
     - services/my-app
   ```

## Legacy `k8/` folder

The old flat `k8/` manifests are kept for reference; **canonical source is `deploy/`**. CI should use `kubectl apply -k deploy/` (see `.github/workflows/deploy-eks.yml`).
