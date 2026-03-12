# Argo CD — too many pods / not working

## Why it breaks on small clusters

The **full** manifest (`install.yaml`) brings up **7+ pods**:

| Component | Purpose | Can remove? |
|-----------|---------|-------------|
| **argocd-server** | API + UI | Keep if you want web UI on cluster |
| **argocd-repo-server** | Git clone / manifests | **Required** |
| **argocd-application-controller** | Sync to cluster | **Required** |
| **argocd-redis** | Cache | **Required** (don’t remove) |
| **argocd-dex-server** | SSO / OIDC | Remove if you only use built-in **admin** |
| **argocd-notifications-controller** | Slack/email etc. | Remove if unused |
| **argocd-applicationset-controller** | ApplicationSet CRD | Remove if you only use `Application` |

On **t2/t3.medium** (or few nodes), pods often stay **Pending** (CPU/memory) or **CrashLoop** (OOM). Then the UI never comes up.

---

## Option A — **Core install** (fewest pods, ~3)

No persistent API server in cluster; GitOps still works. UI only when you run it **locally**.

```bash
# Remove full install if already applied
kubectl delete -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml 2>/dev/null || true
kubectl delete namespace argocd --wait=false
# Wait until namespace gone, or finalize if stuck

kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f \
  https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/core-install.yaml
```

**UI when you need it** (from your machine, uses kubeconfig):

```bash
argocd admin dashboard -n argocd
# Open http://localhost:8080
```

**CLI**:

```bash
argocd login --core
```

---

## Option B — Keep full UI in cluster but **trim** optional pods

After a normal install, delete what you don’t need:

```bash
# SSO not used → removes dex pod
kubectl delete deployment argocd-dex-server -n argocd --ignore-not-found

# No ApplicationSet resources → removes applicationset-controller
kubectl delete deployment argocd-applicationset-controller -n argocd --ignore-not-found

# No notifications configured → removes notifications-controller
kubectl delete deployment argocd-notifications-controller -n argocd --ignore-not-found
```

You should be left with roughly: **server, repo-server, application-controller, redis** (4 pods + any HA extras).

---

## Option C — Full install but **lighter resources** (so pods schedule)

If pods are **Pending**, check:

```bash
kubectl describe pod -n argocd -l app.kubernetes.io/name=argocd-server
```

Patch deployments to lower requests (example — adjust if still OOM):

```bash
kubectl patch deployment argocd-server -n argocd --type=json -p='[
  {"op": "replace", "path": "/spec/template/spec/containers/0/resources/requests/memory", "value": "128Mi"},
  {"op": "replace", "path": "/spec/template/spec/containers/0/resources/requests/cpu", "value": "100m"}
]'
```

Repeat for **argocd-repo-server** and **argocd-application-controller** if they don’t schedule.

---

## Quick checks when “not working”

```bash
kubectl get pods -n argocd -o wide
kubectl get events -n argocd --sort-by='.lastTimestamp' | tail -30
kubectl logs -n argocd deploy/argocd-server --tail=80
```

| Symptom | Likely cause |
|--------|----------------|
| Many **Pending** | Not enough CPU/memory on nodes |
| **CrashLoopBackOff** | OOM or missing `--insecure` behind HTTP ALB |
| UI **502** / timeout | Ingress/NodePort/ALB health check wrong; server not ready |
| **ImagePullBackOff** | Network / ECR pull secret not needed for public images |

---

## Recommended for learning on one small node

1. **Uninstall** full Argo CD and namespace if it’s a mess.
2. Install **core-install** (Option A).
3. Use **`argocd admin dashboard`** when you want the UI — no extra ALB/Ingress needed.
4. When you’re ready for production and bigger nodes, reinstall full `install.yaml` and add Ingress + TLS.
