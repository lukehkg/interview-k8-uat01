# Remove Kubernetes Dashboard — free pod slots

## Full remove (recommended)

```powershell
kubectl delete clusterrolebinding kubernetes-dashboard-default-cluster-admin --ignore-not-found
kubectl delete clusterrolebinding kubernetes-dashboard-admin-user --ignore-not-found
kubectl delete -f https://raw.githubusercontent.com/kubernetes/dashboard/v2.7.0/aio/deploy/recommended.yaml
kubectl delete namespace kubernetes-dashboard
```

If **namespace** hangs **Terminating**, finalize (see `FORCE_CLEANUP_INGRESS.md` namespace section).

## Quick — delete only workload (one pod)

```powershell
kubectl delete deployment kubernetes-dashboard -n kubernetes-dashboard
kubectl delete deployment dashboard-metrics-scraper -n kubernetes-dashboard --ignore-not-found
kubectl delete svc kubernetes-dashboard -n kubernetes-dashboard --ignore-not-found
```

CRB/cluster-scoped resources from recommended.yaml remain until you delete the manifest or CRBs by name.

## After removal

```powershell
kubectl scale deployment ip-viewer -n ip-viewer --replicas=1
```

(if you had scaled ip-viewer to 0 to fit the dashboard)
