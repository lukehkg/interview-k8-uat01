# EKS cost saving — what to change (your stack)

**Terraform only applies `terraform.tfvars`** (not `.example`). After pulling these repo changes, **copy values from `terraform.tfvars.example` into your real `terraform.tfvars`** then `terraform apply`. Kubernetes changes need **`kubectl apply`** (or your GitHub workflow).

Your Terraform already does **single NAT gateway** (good). Below is **what to update** for lower cost without breaking the app.

---

## 1. **Node group (biggest lever)** — `terraform.tfvars`

| Current (example) | Cost impact | Change for savings |
|-------------------|------------|---------------------|
| `node_instance_type = "t3.medium"` | ~2× vCPU, 4GB | **UAT/dev:** `t3.small` or **`t3a.small`** (cheaper) if app fits in memory |
| `node_desired_size = 2`, `min_size = 2` | 2 nodes 24/7 | **UAT nights:** `min_size = 1`, `desired_size = 1` — accept brief unavailability or use **minReplicas: 1** + single node |
| `node_max_size = 3` | Cap | Keep low (e.g. **2**) if you don’t need burst |
| 2 AZs | 2 subnets | **Single AZ** for pure dev saves one AZ of ENI/data transfer complexity but **reduces HA** — only if acceptable |

**Terraform apply after editing:**

```hcl
# Example UAT cost-focused
node_instance_type = "t3.small"   # or t3a.small
node_min_size      = 1
node_desired_size  = 1
node_max_size      = 2
```

**Spot (largest EC2 saving):** EKS managed node groups support **capacity_type = SPOT** in the module — add to `eks_managed_node_groups.default` in `main.tf`:

```hcl
default = {
  # ...
  capacity_type = "SPOT"   # can be interrupted — fine for UAT
}
```

---

## 2. **Kubernetes workloads** — `k8s-hpa.yaml` + Deployment

| Resource | Current | Suggestion |
|----------|---------|------------|
| **HPA `minReplicas`** | 2 | **1** for UAT (one pod on one node) |
| **HPA `maxReplicas`** | 10 | **3–5** if traffic is low |
| **Deployment `replicas`** | 2 | Align with HPA min or **1** if no HPA needed |

Fewer pods → less need for second node → smaller ASG min.

---

## 3. **NAT gateway** — already optimal

You have **`single_nat_gateway = true`** — one NAT instead of per-AZ. **Don’t** set `one_nat_gateway_per_az = true` unless you need HA for NAT.

---

## 4. **ALB**

- **One Ingress** only (no duplicate Service `LoadBalancer`).
- **Delete unused ALBs** in console if orphaned.
- **No HTTPS** until needed — avoids ACM + extra listener complexity (small saving).

---

## 5. **EKS control plane**

- **Control plane price is fixed** per cluster — you can’t shrink it.
- **Avoid** running multiple clusters for the same UAT purpose.
- **Extended support** versions cost more — stay on a standard supported version.

---

## 6. **ECR**

- **Lifecycle policy** — expire untagged / old images so storage doesn’t grow forever.
- **Fewer tags pushed** — workflow already pushes `:sha` + `:latest`; optional: drop `:latest` retention if you don’t need it.

---

## 7. **CloudWatch**

- If you enabled **control plane logging**, set **retention** (e.g. 7–30 days) instead of indefinite.
- EKS module: `cloudwatch_log_group_retention_in_days` if logging is on.

---

## 8. **Schedule scale-down (UAT off-hours)**

- **ASG scheduled action** or **EventBridge + Lambda** to set desired capacity to **0** nights/weekends — **saves EC2 + NAT data** if nothing needs the cluster.
- **Trade-off:** cluster/API still billed; only node + NAT traffic saved unless you also scale node group to 0 (pods must tolerate it or cluster scaledown scripts).

---

## 9. **What NOT to cut blindly**

- **Single node + minReplicas 1** — no AZ redundancy; OK for UAT.
- **Spot only** — interruptions; use mixed or on-demand for anything critical.
- **Removing metrics-server** — breaks HPA; keep it.

---

## 10. **Quick checklist**

- [ ] `terraform.tfvars`: smaller instance type, `min/desired = 1` if acceptable  
- [ ] `main.tf` node group: `capacity_type = "SPOT"` for UAT  
- [ ] `k8s-hpa.yaml`: `minReplicas: 1`, lower `maxReplicas`  
- [ ] One ALB via Ingress only  
- [ ] ECR lifecycle policy  
- [ ] CloudWatch log retention if logging enabled  

---

## Summary

| Area | Where to change |
|------|------------------|
| **EC2 cost** | `node_instance_type`, `min/desired/max`, **SPOT** in `main.tf` |
| **Pod cost** | `k8s-hpa.yaml` + Deployment replicas |
| **Network** | Already single NAT — keep it |
| **ALB** | One Ingress; remove orphans |
| **Ongoing** | ECR lifecycle, log retention, optional schedule scale-down |

Start with **t3a.small + min 1 node + HPA minReplicas 1** and **SPOT** for UAT — usually the largest safe savings.
