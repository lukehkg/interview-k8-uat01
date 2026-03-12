# Kubernetes Dashboard — addons

## NodePort stack (kustomization)

After installing Dashboard from upstream:

```bash
kubectl apply -k kubernetes-addons/k8s-dashboard
```

From this directory:

```bash
kubectl apply -k .
```

Includes: namespace, RBAC admin user, **NodePort** Service.

## ClusterIP Service (manual)

Same Service name as NodePort — **do not apply both**. For ClusterIP only:

```bash
kubectl apply -f kubernetes-addons/k8s-dashboard/00-namespace.yaml
kubectl apply -f kubernetes-addons/k8s-dashboard/rbac-default-sa-cluster-admin.yaml
kubectl apply -f kubernetes-addons/k8s-dashboard/service-clusterip.yaml
```

## Legacy one-liners

```bash
kubectl apply -f kubernetes-addons/k8s-dashboard/service-nodeport.yaml
kubectl apply -f kubernetes-addons/k8s-dashboard/rbac-admin-user.yaml
```
