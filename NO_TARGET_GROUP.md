# ALB has no target group / no targets on port 30080

If the ALB exists but **Listeners** show no forward to a target group, or **Target groups** are empty / wrong port, the **AWS Load Balancer Controller** did not finish reconciling the Ingress.

---

## 1. Confirm Ingress is what owns that ALB

```bash
kubectl get ingress -n ip-viewer -o yaml
```

Look for annotations:

- `alb.ingress.kubernetes.io/load-balancer-arn` — should match the ALB you’re viewing.
- If **no ARN**, this Ingress didn’t create that ALB (wrong ALB in console).

```bash
kubectl describe ingress -n ip-viewer ip-viewer
```

Check **Events** at the bottom for errors (IAM, subnets, TG create failed).

---

## 2. IngressClass must exist

```bash
kubectl get ingressclass
```

You need **`alb`** pointing at the AWS LB controller. If missing:

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/main/docs/install/v2_7_0_full.yaml
# or reinstall helm chart — chart usually creates IngressClass
```

---

## 3. Service must be NodePort for `target-type: instance`

```bash
kubectl get svc -n ip-viewer ip-viewer -o wide
```

Must show **NodePort** and **30080:80**. If still **ClusterIP**, controller can’t register instance targets on 30080.

```bash
kubectl apply -f k8/k8s-service.yaml
# wait then re-apply ingress or delete/recreate ingress
```

---

## 4. Controller logs (why TG wasn’t created)

```bash
kubectl -n kube-system logs -l app.kubernetes.io/name=aws-load-balancer-controller --tail=100
```

Search for **CreateTargetGroup**, **Unauthorized**, **subnet**, **security group**. Fix IAM or subnets, then reconcile.

---

## 5. Force clean recreate (often fixes half-created ALB)

```bash
# Note the ALB name/ARN in console — you’ll delete it.
kubectl delete ingress -n ip-viewer ip-viewer

# In AWS Console: EC2 → Load Balancers → delete the orphaned ALB if still there
# (or leave it; next Ingress may create a new one)

# Reapply in order
kubectl apply -f k8/k8s-namespace.yaml
kubectl apply -f k8/k8s-deployment.yaml
kubectl apply -f k8/k8s-service.yaml
kubectl get svc -n ip-viewer ip-viewer  # confirm NodePort 30080
kubectl apply -f k8/k8s-ingress.yaml

# Wait 2–5 minutes
kubectl describe ingress -n ip-viewer ip-viewer
```

---

## 6. If instance mode keeps failing — use IP mode + subnets

Some accounts/node groups work better with **target-type: ip** when you **pin public subnets** and **manage-backend-security-group-rules**.

Use **`k8/k8s-ingress-ip.yaml`** (see repo) and set:

```yaml
alb.ingress.kubernetes.io/subnets: subnet-xxx,subnet-yyy
```

Use **`terraform output public_subnet_ids`** values.

Service can stay **ClusterIP** for ip mode.

---

## 7. IAM for controller

Controller must be allowed **elasticloadbalancing:CreateTargetGroup**, **RegisterTargets**, etc.  
If TG is never created, **alb_controller_role_arn** policy is usually the cause — compare with upstream `iam_policy.json` for your controller version.

---

## Summary

| Symptom | Likely cause |
|--------|----------------|
| ALB exists, **no TG** | Reconcile failed mid-way — logs + delete Ingress/ALB + reapply. |
| **No targets on 30080** | Service not NodePort, or instance mode not supported for your setup — try **ip** mode + subnets. |
| **Wrong ALB** | Multiple ALBs — match **load-balancer-arn** on Ingress to console. |
