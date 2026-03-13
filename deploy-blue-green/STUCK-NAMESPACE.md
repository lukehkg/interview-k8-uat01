# Unblock stuck Terminating namespace (ip-viewer)

If deploy fails with **"namespace ip-viewer is being terminated"** or **"unable to create new content in namespace ip-viewer because it is being terminated"**, the namespace is stuck. Run these once (from a machine with `kubectl` and cluster access):

```bash
# 1. Point kubectl at your EKS cluster
aws eks update-kubeconfig --name txodds-app01-uat01-eks --region eu-west-2

export NS=ip-viewer

# 2. Remove Ingress finalizers (so ALB controller can release the ALB)
for ing in $(kubectl get ingress -n $NS -o name 2>/dev/null); do
  kubectl get $ing -n $NS -o json | jq 'del(.metadata.finalizers)' | kubectl replace -f -
done

# 3. Force-finalize the namespace
kubectl get namespace $NS -o json | jq 'del(.spec.finalizers)' | kubectl replace --raw "/api/v1/namespaces/$NS/finalize" -f -

# 4. Wait a few seconds, then re-run your deploy workflow
```

The GitHub Actions deploy workflows now run a similar step automatically before apply, so re-running the workflow after pushing may also clear the namespace and then apply.
