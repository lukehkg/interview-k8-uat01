# EKS / ALB / Ingress — consolidated notes (archive)

> **Purpose:** Single record of troubleshooting runbooks. Not used by scripts or CI.  
> **Cluster:** `txodds-app01-uat01-eks` · **Region:** `eu-west-2` · **Namespace:** `ip-viewer`  
> **Consolidated from:** multiple `.md` files removed during cleanup.

---

## Table of contents

1. [Force cleanup Ingress / finalizers](#1-force-cleanup-ingress--finalizers)
2. [Ingress stuck — escalation (short)](#2-ingress-stuck--escalation-short)
3. [No target group / no targets on 30080](#3-no-target-group--no-targets-on-30080)
4. [ALB + Ingress fix (instance vs ip mode)](#4-alb--ingress-fix-instance-vs-ip-mode)
5. [Troubleshooting ALB URL](#5-troubleshooting-alb-url)
6. [ALB HTTP not working (instance mode)](#6-alb-http-not-working-instance-mode)
7. [Forbidden and controller](#7-forbidden-and-controller)
8. [Ingress stuck root cause](#8-ingress-stuck-root-cause)
9. [YAML path check (ALB → pod)](#9-yaml-path-check-alb--pod)
10. [ip-viewer /health](#10-ip-viewer-health)
11. [GitHub setup & OIDC](#11-github-setup--oidc)

---

## 1. Force cleanup Ingress / finalizers

**Source:** `FORCE_CLEANUP_INGRESS.md` (repo + TXODDS root)

### Step 1 — See what’s stuck

```bash
kubectl get ingress -n ip-viewer
kubectl get ingress -n ip-viewer ip-viewer -o yaml
```

If it exists for a long time with **deletionTimestamp**, it’s blocked by **finalizers**.

### Step 2 — Remove finalizers

**Bash:**

```bash
kubectl patch ingress ip-viewer -n ip-viewer -p '{"metadata":{"finalizers":null}}' --type=merge
```

**PowerShell:**

```powershell
kubectl get ingress ip-viewer -n ip-viewer -o json | ConvertFrom-Json | ForEach-Object {
  $_.metadata.finalizers = $null
  $_ | ConvertTo-Json -Depth 20 | kubectl replace --raw /apis/networking.k8s.io/v1/namespaces/ip-viewer/ingresses/ip-viewer -f -
}
```

**JSON patch:**

```bash
kubectl patch ingress ip-viewer -n ip-viewer --type=json -p='[{"op": "remove", "path": "/metadata/finalizers"}]'
```

If that fails:

```bash
kubectl patch ingress ip-viewer -n ip-viewer -p '{"metadata":{"finalizers":[]}}' --type=merge
```

### Step 3 — Confirm gone

```bash
kubectl get ingress -n ip-viewer
kubectl delete ingress ip-viewer -n ip-viewer --force --grace-period=0
```

### Step 4 — Orphan ALB

EC2 → Load Balancers → delete old ALB if not needed.

### Step 5 — Re-create

```bash
kubectl apply -f k8/k8s-namespace.yaml
kubectl apply -f k8/k8s-service.yaml
kubectl apply -f k8/k8s-deployment.yaml
kubectl apply -f k8/k8s-ingress.yaml
```

### Step 7 — If patch still does nothing

**A. kubectl edit** — delete every line under `finalizers:`, save.

**B. Controller re-adds finalizers** — scale to 0, patch, delete, scale back:

```bash
kubectl -n kube-system scale deployment aws-load-balancer-controller --replicas=0
kubectl patch ingress ip-viewer -n ip-viewer --type=merge -p "{\"metadata\":{\"finalizers\":[]}}"
kubectl delete ingress ip-viewer -n ip-viewer --force --grace-period=0
kubectl -n kube-system scale deployment aws-load-balancer-controller --replicas=1
```

**C. Namespace stuck** — patch namespace finalizers or `kubectl replace --raw .../finalize`.

---

## 2. Ingress stuck — escalation (short)

**Source:** `txodds-k8-uat01/FORCE_CLEANUP_INGRESS.md`

1. Scale controller to 0  
2. `kubectl edit ingress ip-viewer -n ip-viewer` — remove finalizers  
3. `kubectl delete ingress ip-viewer -n ip-viewer --force --grace-period=0`  
4. Or delete namespace  
5. Scale controller back to 1  
6. Recreate with `kubectl apply -f k8/...`

---

## 3. No target group / no targets on 30080

**Source:** `NO_TARGET_GROUP.md`

- Confirm Ingress owns the ALB (`alb.ingress.kubernetes.io/load-balancer-arn`).
- `kubectl describe ingress -n ip-viewer ip-viewer` — Events.
- IngressClass **alb** must exist.
- Service must be **NodePort** with **30080:80** for `target-type: instance`.
- Controller logs: `kubectl -n kube-system logs -l app.kubernetes.io/name=aws-load-balancer-controller --tail=100`
- Force clean: delete Ingress, optionally delete orphan ALB, reapply in order (namespace → deployment → service → confirm NodePort → ingress).
- **IP mode fallback:** `k8/k8s-ingress-ip.yaml` + `alb.ingress.kubernetes.io/subnets` — Service can stay ClusterIP.

| Symptom | Likely cause |
|--------|----------------|
| ALB exists, no TG | Reconcile failed — logs + delete + reapply |
| No targets on 30080 | Service not NodePort or use ip mode + subnets |
| Wrong ALB | Match load-balancer-arn on Ingress |

---

## 4. ALB + Ingress fix (instance vs ip mode)

**Source:** `ALB_INGRESS_FIX.md`

- **ip mode:** ALB → pod IPs — SG must allow ALB → pod:5000; easy to get 502.
- **instance mode + NodePort:** ALB → node:30080 → kube-proxy → pod:5000.

Apply order:

```bash
kubectl apply -f k8/k8s-service.yaml
kubectl delete ingress -n ip-viewer ip-viewer --ignore-not-found=true
kubectl apply -f k8/k8s-ingress.yaml
```

**Backend port:** Ingress backend `port.number` must match **Service port (80)**, not containerPort 5000.

Optional: `alb.ingress.kubernetes.io/subnets` for public subnets.

---

## 5. Troubleshooting ALB URL

**Source:** `TROUBLESHOOTING_ALB.md`

- `kubectl get ingress -n ip-viewer -o wide` — use ADDRESS with **http://**
- Target groups in console — targets **healthy**; CLI:

```bash
aws elbv2 describe-target-groups --region eu-west-2 --query 'TargetGroups[?contains(TargetGroupName, `ip`) || contains(TargetGroupName, `k8s`)].{Name:TargetGroupName,ARN:TargetGroupArn}' --output table
aws elbv2 describe-target-health --target-group-arn TG_ARN --region eu-west-2
```

- **manage-backend-security-group-rules: "true"** on Ingress; re-apply after changes.
- In-cluster test:

```bash
kubectl -n ip-viewer run curl --rm -it --restart=Never --image=curlimages/curl -- curl -s -o /dev/null -w "%{http_code}" http://ip-viewer.ip-viewer.svc.cluster.local/
```

---

## 6. ALB HTTP not working (instance mode)

**Source:** `ALB_HTTP_NOT_WORKING.md`

- **504/timeout** — SG blocking **30080** or no targets.
- **502** — targets unhealthy or no backend.
- Node SG must allow **TCP 30080** from **ALB SG**.
- Service must show NodePort **30080**; pods Ready **1/1**.
- Test nodePort with curl to `NODE_IP:30080`.
- Fallback: ip mode + `k8/k8s-ingress-ip.yaml` + public subnets.

---

## 7. Forbidden and controller

**Source:** `FORBIDDEN_AND_CONTROLLER.md`

- Identity: AWS IAM + `kubectl auth can-i` — different user may lack access entry.
- Controller scaled to **0** → webhook no endpoints → Ingress API blocked; finalizers never clear.
- Fix: scale controller back to 1; `helm upgrade --install ... --reuse-values` to restore webhooks.
- EKS access entry + `eks:AccessKubernetesApi` for other users.

---

## 8. Ingress stuck root cause

**Source:** `INGRESS_STUCK_ROOT_CAUSE.md`

1. Controller pods not running → finalizer never cleared.
2. Webhooks still registered but Service has no endpoints → InternalError on any Ingress write.
3. Fix: delete validating/mutating webhook `aws-load-balancer-webhook`, patch finalizers off Ingress, then Helm reinstall controller with IRSA + `keepTLSSecret=true`.

Prevention: don’t leave controller at 0; delete webhooks before patching if controller is removed.

---

## 9. YAML path check (ALB → pod)

**Source:** `K8S_ALB_PATH_CHECK.md`

Traffic path (instance mode):

`ALB:80 → TG instances:30080 → kube-proxy → Service :80 → Pod :5000`

| Layer | Must match |
|-------|------------|
| Ingress backend port | Service port **80** |
| Service targetPort | **5000** = containerPort |
| Service nodePort | **30080** = healthcheck-port |
| Service type | **NodePort** for instance mode |

Apply order: controller running → namespace → deployment (rollout) → service (endpoints) → ingress.

---

## 10. ip-viewer /health

**Source:** `IP_VIEWER_HEALTH.md`

- **GET /health** → 200 + `{"status":"ok"}` in app.
- Ingress can use **/** for healthcheck until new image live; then `k8s-ingress-health.yaml` with **/health**.
- After switching to /health, old pods without route → unhealthy until rollout completes.

---

## 11. GitHub setup & OIDC

**Source:** `GITHUB_SETUP.md`

- Repo: `lukehkg/txodds-k8-uat01`
- Terraform: `github_owner`, `github_repo` in tfvars; OIDC provider for `token.actions.githubusercontent.com`.
- Secrets: **`AWS_GITHUB_ROLE_ARN`**, **`AWS_LBC_ROLE_ARN`**
- Workflow: `deploy-eks.yml` — Helm **`keepTLSSecret=true`** to avoid webhook CA drift.
- If Ingress apply fails x509: delete `validatingwebhookconfiguration aws-load-balancer-webhook`, re-apply; or reinstall controller with keepTLSSecret.
- If "client to provide credentials": apply `eks_github_actions_access.tf` for EKS access entry.

---

*End of archive. Redeploy: **`kubectl apply -k deploy/`** (canonical). Legacy `k8/` kept for reference only.*
