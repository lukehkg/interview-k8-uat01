# ALB + Ingress not working reliably — what we changed

## Problems with `target-type: ip`

- ALB sends traffic to **pod IPs** in private subnets.
- **Security groups** must allow ALB → each pod ENI on **port 5000**; easy to get wrong → **502** / **unhealthy targets**.
- **`manage-backend-security-group-rules`** helps but depends on controller version and cluster setup.

## Fix: `target-type: instance` + **NodePort**

- ALB targets **node IPs** on a fixed **nodePort (30080)**.
- Traffic: **ALB → node:30080 → kube-proxy → pod:5000**.
- Node security group already allows node-to-node; controller adds **ALB SG → node SG on 30080**.

## What to apply (order matters)

```bash
# 1) Service must be NodePort before Ingress reconciles instance targets
kubectl apply -f k8/k8s-service.yaml

# 2) Delete old Ingress if switching from ip → instance (clean target group)
kubectl delete ingress -n ip-viewer ip-viewer --ignore-not-found=true

# 3) Apply new Ingress
kubectl apply -f k8/k8s-ingress.yaml
```

Wait **2–3 minutes**, then:

```bash
kubectl get ingress -n ip-viewer
# open http://<ADDRESS>
```

## If you already had an ALB (ip mode)

Deleting the Ingress may delete the old ALB; the new Ingress creates a **new** ALB with instance targets. Update any DNS/bookmarks to the new hostname.

## Backend port bug (fixed)

Ingress **backend `port.number`** must match the **Service `port`** (80), **not** containerPort (5000).  
Root `k8s-ingress.yaml` had **5000** — that breaks routing.

## Optional: public subnets

If the ALB is created in the wrong subnets, set:

```yaml
alb.ingress.kubernetes.io/subnets: subnet-xxxx,subnet-yyyy
```

Use your **public** subnet IDs (tagged `kubernetes.io/role/elb`).

## Still broken?

```bash
kubectl describe ingress -n ip-viewer ip-viewer
kubectl -n kube-system logs -l app.kubernetes.io/name=aws-load-balancer-controller --tail=50
```

Check **EC2 → Target Groups** → targets should be **instances** on port **30080**, state **healthy**.
