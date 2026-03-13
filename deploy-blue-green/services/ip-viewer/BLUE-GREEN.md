# Blue-Green deployment for ip-viewer

Traffic is sent to one slot (blue or green). You deploy the new image to the **inactive** slot, verify it, then switch the Service to the new slot.

## Current layout

- **Deployments:** `ip-viewer-blue`, `ip-viewer-green` (same app, different `version` label).
- **Service `ip-viewer`** selector: `app: ip-viewer`, `version: blue` or `version: green`. Only pods matching the selector get traffic.
- **Default:** Blue is active (selector `version: blue`), Green has 0 replicas.

## Release flow (when you change ip-viewer)

Assume **blue** is live. Deploy new image to **green**, then cut over.

### 1. Build and push new image

Same as today (CI or locally):

```bash
# Example: build and push
docker build -t 433771477647.dkr.ecr.eu-west-2.amazonaws.com/ip-viewer:<tag> .
docker push 433771477647.dkr.ecr.eu-west-2.amazonaws.com/ip-viewer:<tag>
```

### 2. Deploy new image to the inactive slot (green)

```bash
kubectl -n ip-viewer set image deployment/ip-viewer-green ip-viewer=433771477647.dkr.ecr.eu-west-2.amazonaws.com/ip-viewer:<tag>
kubectl -n ip-viewer scale deployment ip-viewer-green --replicas=1
kubectl -n ip-viewer rollout status deployment/ip-viewer-green
```

### 3. (Optional) Smoke test green

e.g. port-forward and hit the app, or hit a test URL if you have one:

```bash
kubectl -n ip-viewer port-forward deployment/ip-viewer-green 5000:5000
# curl http://localhost:5000/
```

### 4. Switch traffic to green

```bash
kubectl -n ip-viewer patch svc ip-viewer -p '{"spec":{"selector":{"app":"ip-viewer","version":"green"}}}'
```

ALB will now send traffic to green pods.

### 5. Scale down blue (old version)

```bash
kubectl -n ip-viewer scale deployment ip-viewer-blue --replicas=0
```

(Optional) Update HPA for next time: set `ip-viewer-green` HPA `minReplicas: 1` and `ip-viewer-blue` HPA `minReplicas: 0` so green is the active slot.

### 6. Next release

Next time, **green** is live and **blue** is inactive. Repeat the same steps but:

- Set image and scale **blue** to 1.
- Patch Service selector to `version: blue`.
- Scale **green** to 0.

So you alternate: blue → green → blue → green.

## Rollback

If green is bad after cutover, point traffic back to blue and scale green down:

```bash
kubectl -n ip-viewer patch svc ip-viewer -p '{"spec":{"selector":{"app":"ip-viewer","version":"blue"}}}'
kubectl -n ip-viewer scale deployment ip-viewer-green --replicas=0
kubectl -n ip-viewer scale deployment ip-viewer-blue --replicas=1
```

## One-off: first-time setup (already on blue-green)

If the cluster was using a single `ip-viewer` deployment before, apply the new manifests once so blue/green and the Service selector exist. After that, use the release flow above.
