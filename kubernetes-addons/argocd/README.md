# Argo CD — Kubernetes addons

Ingress manifests all use name **`argocd-server`** — apply **only one**.

## Base (namespace + NodePort Service)

```bash
kubectl apply -k kubernetes-addons/argocd
```

Install Argo CD server first (Helm or upstream), then expose with **one** Ingress:

```bash
# Shared ALB group (instance mode) — same group as ip-viewer
kubectl apply -f kubernetes-addons/argocd/ingress-argocd-shared-alb-instance.yaml

# Or dedicated ALB
kubectl apply -f kubernetes-addons/argocd/ingress-argocd-dedicated-alb.yaml

# Or generic ALB variant
kubectl apply -f kubernetes-addons/argocd/ingress-argocd-alb.yaml
```

Switching: `kubectl delete ingress argocd-server -n argocd` then apply the other file.

## Why not one kustomization for each Ingress?

Kustomize load restrictions forbid referencing parent `../` YAML from overlay dirs. Ingresses share the same resource name, so they stay as separate files next to the base `kustomization.yaml`.
