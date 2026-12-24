```
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: src-posix-mapper-prod
  namespace: canfar-argocd
  labels:
    argocd.argoproj.io/domain: src.canfar.net
    argocd.argoproj.io/environment: production
    argocd.argoproj.io/service: posix-mapper
spec:
  project: canfar
  sources:
    - repoURL: oci://images.opencadc.org/platform/charts/posix-mapper
      path: .
      targetRevision: 0.6.2
      helm:
        valueFiles:
          - $values/helm/values/src.canfar.net/posix-mapper/base.yaml
          - $values/helm/values/src.canfar.net/posix-mapper/prod.yaml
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
