# reg-oai-cadc-content

Helm sub-chart that packages static OAI-PMH XML for the `cadc.nrc.ca` managed authority. The ConfigMap is mounted at `/content` on the `reg` service pod.

Upstream `reg` expects this layout; see [OAI publishing content](https://github.com/opencadc/reg/tree/main/reg#oai-publishing-content).

Deployed as a dependency of [`../reg-stack`](../reg-stack) (CADC West umbrella chart).