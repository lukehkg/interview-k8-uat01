# Open `/docs` on the bare ALB URL

## Problem

`http://<ALB_DNS>/docs` returned **404** because the **default** rule sends everything to **ip-viewer** (Flask), which has no `/docs`.

## Fix

**`ingress-alb-path-docs.yaml`** adds path-based rules on the **same ALB** (group `ip-viewer`):

| Path | Backend |
|------|--------|
| `/docs` (Prefix) | api-jwt-demo |
| `/openapi.json` (Exact) | api-jwt-demo |
| `/redoc` (Prefix) | api-jwt-demo |

## Apply

```bash
kubectl apply -f apps/api-jwt-demo/k8s/ingress-alb-path-docs.yaml
```

## Use

- **Swagger UI:** `http://k8s-ipviewer-....elb.amazonaws.com/docs`  
- **OpenAPI JSON:** `http://.../openapi.json`  
- **ReDoc:** `http://.../redoc`

**Note:** FastAPI may redirect `/docs/` → `/docs`; use **`/docs`** without trailing slash if you see 307.

## Full API on bare ALB

Only **paths above** are routed to api-jwt. **`/auth/login`**, **`/api/me`**, etc. still need either:

- **Host:** `api-jwt.example.com` (existing host-based Ingress), or  
- Add more path prefixes to this Ingress (not ideal), or  
- Use **Postman** with Host header / CNAME.
