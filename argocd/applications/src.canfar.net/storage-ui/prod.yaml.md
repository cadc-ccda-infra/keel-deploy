```
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: src-storage-ui-prod
  namespace: canfar-argocd
  labels:
    argocd.argoproj.io/domain: src.canfar.net
    argocd.argoproj.io/environment: production
    argocd.argoproj.io/service: storage-ui
spec:
  project: canfar
  sources:
    - repoURL: oci://images.opencadc.org/client/charts/storage-ui
      targetRevision: 1.4.8
      path: .
      helm:
        valueFiles:
          - $values/helm/values/src.canfar.net/storage-ui/base.yaml
          - $values/helm/values/src.canfar.net/storage-ui/prod.yaml
    - repoURL: https://github.com/cadc-ccda-infra/keel-deploy.git
      targetRevision: main
      ref: values
  destination:
    server: https://kubernetes.default.svc
    namespace: canfar-src-production
  syncPolicy:
    syncOptions:
      - CreateNamespace=true
    automated:
      prune: true
      selfHeal: true
```
