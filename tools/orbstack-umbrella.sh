#!/usr/bin/env bash
# Tractus-X umbrella 26.06.01 (decentralized IdentityHub profile) on OrbStack Kubernetes.
# Run one step at a time:   ./orbstack-umbrella.sh <step>
#   preflight   show what will be used (read-only)
#   ingress     install ingress-nginx (LoadBalancer -> OrbStack exposes it on localhost:80/443)
#   coredns     make *.tx.test, provider/consumer.local|intranet, issuerservice.local resolve
#               INSIDE the cluster to the ingress controller (via ConfigMap kube-system/coredns-custom)
#   hosts       print the /etc/hosts lines for your Mac (you add them with sudo yourself)
#   install     helm install the umbrella profile
#   status      pods / ingresses overview
#   coredns-restore   delete coredns-custom again
#   uninstall   helm uninstall umbrella + delete namespace (ingress-nginx stays)
set -euo pipefail

CTX=orbstack                       # never falls back to the current context (there are AKS contexts in kubeconfig)
NS=umbrella
HERE="$(cd "$(dirname "$0")" && pwd)"
UMBRELLA_DIR="${UMBRELLA_DIR:-$HERE/../../tractus-x-umbrella}"   # git clone https://github.com/eclipse-tractusx/tractus-x-umbrella
VALUES=values-adopter-decentralized-identityhub.yaml
INGRESS_NGINX_CHART_VERSION=4.15.1   # latest as of 1 Dec 2026 (controller v1.15.1)

K() { kubectl --context "$CTX" "$@"; }
H() { helm --kube-context "$CTX" "$@"; }

DNS_NAMES=(provider.local provider.intranet consumer.local consumer.intranet issuerservice.local)
# ingress hosts rendered by umbrella-26.06.01 + values-adopter-decentralized-identityhub.yaml
TX_TEST_HOSTS=(bdrs-server.tx.test dataprovider-dtr.tx.test dataprovider-submodelserver.tx.test)

preflight() {
  echo "kube context : $CTX"; K version 2>/dev/null | head -2 || { echo "OrbStack Kubernetes is not running"; exit 1; }
  echo "umbrella     : $(git -C "$UMBRELLA_DIR" describe --tags --always)"
  echo "helm         : $(helm version --short)"
  echo "ports 80/443 on localhost:"; lsof -nP -iTCP:80 -iTCP:443 -sTCP:LISTEN || echo "  free"
  echo "CoreDNS Corefile:"; K -n kube-system get cm coredns -o jsonpath='{.data.Corefile}'
}

ingress() {
  helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx >/dev/null 2>&1 || true
  helm repo update ingress-nginx
  H upgrade --install ingress-nginx ingress-nginx/ingress-nginx --version "$INGRESS_NGINX_CHART_VERSION" \
    --namespace ingress-nginx --create-namespace \
    --set controller.service.type=LoadBalancer \
    --set controller.ingressClassResource.default=true \
    --set controller.allowSnippetAnnotations=true \
    --wait --timeout 5m
  K -n ingress-nginx get svc ingress-nginx-controller
}

coredns() {
  # OrbStack's CoreDNS imports /etc/coredns/custom/*.server from the optional ConfigMap "coredns-custom".
  # We only create that ConfigMap; the main "coredns" ConfigMap stays untouched.
  local ip; ip=$(K -n ingress-nginx get svc ingress-nginx-controller -o jsonpath='{.spec.clusterIP}')
  [ -n "$ip" ] || { echo "ingress-nginx not installed yet"; exit 1; }
  K -n kube-system get cm coredns-custom >/dev/null 2>&1 && ! K -n kube-system get cm coredns-custom -o jsonpath='{.metadata.labels.app\.kubernetes\.io/part-of}' | grep -q tractusx-local \
    && { echo "coredns-custom exists and is not ours, stopping"; exit 1; }
  local zones="tx.test:53"; for n in "${DNS_NAMES[@]}"; do zones+=" $n:53"; done
  local block
  block=$(printf '%s {\n    errors\n    cache 30\n    template IN A {\n        answer "{{ .Name }} 60 IN A %s"\n    }\n    template IN AAAA {\n    }\n}\n' "$zones" "$ip")
  K -n kube-system create cm coredns-custom --from-literal=tractusx.server="$block" --dry-run=client -o yaml \
    | K label --local -f - app.kubernetes.io/part-of=tractusx-local -o yaml | K -n kube-system apply -f -
  K -n kube-system rollout restart deployment coredns
  K -n kube-system rollout status deployment coredns --timeout 2m
  K -n default run dnstest --image=busybox:1.36 --restart=Never --rm -i -- sh -c 'for n in provider.local consumer.intranet issuerservice.local bdrs-server.tx.test kubernetes.default.svc.cluster.local; do nslookup $n | grep -A1 "^Name"; done' || true
}

coredns_restore() { K -n kube-system delete cm coredns-custom && K -n kube-system rollout restart deployment coredns; }

hosts() {
  echo "# --- tractus-x umbrella (OrbStack, ingress on localhost) ---"
  for n in "${DNS_NAMES[@]}" "${TX_TEST_HOSTS[@]}"; do echo "127.0.0.1    $n"; done
  echo "# --- end tractus-x ---"
  echo
  echo "Add with:  ./orbstack-umbrella.sh hosts | sudo tee -a /etc/hosts"
}

install() {
  cd "$UMBRELLA_DIR/charts/umbrella"
  H install -f "$VALUES" umbrella . --namespace "$NS" --create-namespace --timeout 20m
}

status() { K -n "$NS" get pods; K -n "$NS" get ingress; }

uninstall() { H uninstall umbrella --namespace "$NS" || true; K delete namespace "$NS" --wait=false || true; }

case "${1:-}" in
  preflight|ingress|coredns|hosts|install|status|uninstall) "$1" ;;
  coredns-restore) coredns_restore ;;
  *) sed -n '2,14p' "$0"; exit 1 ;;
esac
