# EKS Pods Connecting to AWS Services (S3, RDS)

How to let ip-viewer (or any pod) in EKS reach **RDS** and **S3** securely.

---

## 1. RDS (Database)

### Network

- **VPC**: Put the EKS cluster and the RDS instance in the **same VPC** (or peered VPCs with routes).
- **Security groups**:
  - RDS security group must **allow inbound** from the EKS node or pod security group (e.g. TCP 5432 for Postgres).
  - EKS nodes/pods need **outbound** allowed (default usually does).

### Credentials

- **No IAM for DB auth**: RDS uses username/password (or IAM auth if you enable it). So the pod needs the connection string.
- **Recommended**: Store the URL in a **Kubernetes Secret**, mount or inject as env into the pod.

Example (set in deployment or via Secret):

```yaml
env:
  - name: DATABASE_URL
    valueFrom:
      secretKeyRef:
        name: ip-viewer-db-secret
        key: database-url
```

Create the secret (e.g. from literal or from AWS Secrets Manager with a sidecar/csi):

```bash
kubectl create secret generic ip-viewer-db-secret -n ip-viewer \
  --from-literal=database-url='postgresql://user:pass@rds-endpoint:5432/mydb'
```

### Summary for RDS

| What            | Action |
|-----------------|--------|
| Reachability    | Same VPC; RDS SG allows inbound from EKS nodes/pods on DB port. |
| Credentials     | Secret with `DATABASE_URL`; pod env from that Secret. |
| Test in pod     | Call `GET /status`; `database.status` will be `ok` or show error. |

---

## 2. S3

### Authentication: IRSA (recommended)

Use **IAM Roles for Service Accounts (IRSA)** so the pod gets temporary AWS credentials and does **not** need access keys in env.

1. **Create an IAM role** that has a trust policy allowing your EKS OIDC provider and the `ip-viewer` namespace/service account.
2. **Attach a policy** to that role granting the needed S3 actions (e.g. `s3:GetObject`, `s3:PutObject`, `s3:ListBucket`) on the desired bucket(s).
3. **Annotate the Kubernetes ServiceAccount** used by the pod with that role ARN:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: ip-viewer
  namespace: ip-viewer
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::ACCOUNT_ID:role/ip-viewer-s3-role
```

4. **Pod spec**: use `serviceAccountName: ip-viewer` and do **not** set `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`. The pod will use the role; **boto3** in the app picks it up automatically.

### Optional: Env vars

If you cannot use IRSA, you can pass credentials via env (less secure):

- `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_REGION` (and optionally `AWS_SESSION_TOKEN`).

Prefer IRSA so secrets are not stored in the cluster.

### Summary for S3

| What       | Action |
|------------|--------|
| Auth       | IRSA: IAM role + ServiceAccount annotation; no keys in pod. |
| Network    | S3 is public API; no VPC/security group needed if nodes have internet or VPC endpoint. |
| Test in pod| Set `S3_BUCKET` and `AWS_REGION`; call `GET /status`; `s3.status` will be `ok` or show error. |

---

## 3. Using the ip-viewer `/status` endpoint

After configuring the pod:

1. **Database**: Set `DATABASE_URL` (e.g. from a Secret) in the deployment. Optionally set `S3_BUCKET` and `AWS_REGION` for S3.
2. From inside the cluster or via port-forward/ingress, call:

   ```bash
   curl http://<pod-or-service>/status
   ```

3. Response example:

   ```json
   {
     "app": "ip-viewer",
     "database": { "status": "ok", "message": "connected" },
     "s3":      { "status": "ok", "message": "accessible", "bucket": "my-bucket" }
   }
   ```

If a backend is not configured, you get `"status": "not_configured"`. If there is a permission or network error, you get `"status": "error"` and a `"message"` with details.

---

## 4. Checklist

| Goal              | RDS | S3 |
|-------------------|-----|----|
| Pod can reach it  | Same VPC; RDS SG allows EKS nodes/pods | N/A (API) or VPC endpoint |
| Pod can authenticate | Secret with `DATABASE_URL` | IRSA (role on ServiceAccount) |
| Test from app     | `GET /status` → `database` | `GET /status` → `s3` |

For **minimal change**: add a Secret for `DATABASE_URL`, allow RDS SG from EKS, and set `S3_BUCKET` + IRSA for S3; then use `/status` to verify both from the pod.
