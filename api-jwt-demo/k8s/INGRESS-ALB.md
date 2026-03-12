# Share existing ALB — public IP / DNS test

## Yes — same ALB as ip-viewer

Use **`ingress-alb-shared.yaml`**: same **`group.name: ip-viewer`** → **one ALB**, extra **listener rule** by **Host**.

## Prerequisites

1. **api-jwt-demo** Deployment **Running** (pod ready).
2. **Service** is **NodePort 30084**:
   ```bash
   kubectl apply -f k8s/service-nodeport.yaml
   ```
3. **Ingress** uses **healthcheck-port `30084`** (matches NodePort).

## Apply Ingress

Edit **`host:`** in `ingress-alb-shared.yaml` (e.g. `api-jwt.uat.yourdomain.com`), then:

```bash
kubectl apply -f k8s/ingress-alb-shared.yaml
```

## DNS

CNAME your host → **same ALB DNS** as ip-viewer:

```bash
kubectl get ingress -n ip-viewer ip-viewer -o jsonpath="{.status.loadBalancer.ingress[0].hostname}{'\n'}"
```

## Test from internet

```bash
curl -sI -H "Host: api-jwt.example.com" http://<ALB_DNS>/health
curl -s -H "Host: api-jwt.example.com" http://<ALB_DNS>/docs
```

Postman: **baseUrl** = `http://api-jwt.yourdomain.com` (your real host).

## Without DNS

Browser needs the Host header — use a real DNS name or a local hosts file **only works if ALB has a stable IP** (ALB is hostname-based; **CNAME is correct**).

## Pod limit

If the new pod can’t schedule, free a slot or add a node (same as other apps on this cluster).
