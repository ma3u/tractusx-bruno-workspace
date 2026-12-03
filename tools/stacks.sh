#!/usr/bin/env bash
# Start and stop the local Tractus-X stacks one by one (OrbStack).
#
#   tools/stacks.sh status              what runs, with memory
#   tools/stacks.sh stop  <stack>       stop one stack
#   tools/stacks.sh start <stack>       start it again
#
# Stacks:
#   edc012   Tractus-X EDC 0.12.3, umbrella 26.06.01 on OrbStack Kubernetes (namespace "umbrella").
#            The vaults run in dev mode (in memory), the connectors' Postgres has no volume and BDRS keeps its
#            directory in memory: stopping those would wipe the stack. So "stop" scales only the stateless pods to 0
#            (registry, control and data planes, data backend) and keeps the vaults, Postgres, IdentityHubs,
#            IssuerService and BDRS. "start" scales them back. Nothing has to be seeded again.
#   edc10    Tractus-X EDC 1.0 Industry Core: docker compose project "tx-edc10" (edc-1.0-stack, with the ICHub).
#            Its runtimes keep everything in memory, so "stop" removes the containers and "start" builds the
#            stack again (stack.sh up, ichub.sh up: about 3 minutes). Then run tools/sync-secrets.sh in the
#            onboarding collection.
#
# The other stacks on the machine show up in "status" only; this script never touches them.
set -euo pipefail

CTX=orbstack                                  # never the current kube context: kubeconfig may hold AKS clusters
NS=umbrella
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EDC10_DIR="${EDC10_DIR:-$HERE/edc-1.0-stack}"
[ -x "$EDC10_DIR/stack.sh" ] || EDC10_DIR="$HERE/../edc-1.0-stack"
[ -x "$EDC10_DIR/stack.sh" ] || EDC10_DIR="$HERE/../../edc-1.0-stack"
UMBRELLA_STATELESS=(umbrella-digital-twin-registry
  umbrella-provider-connector-controlplane umbrella-provider-connector-dataplane
  umbrella-consumer-connector-controlplane umbrella-consumer-connector-dataplane
  umbrella-simple-data-backend tck-echo)
ANNOTATION=stacks.tractus-x/replicas

K() { kubectl --context "$CTX" -n "$NS" "$@"; }
mem() {  # sum the memory of the given containers, in MiB
  [ $# -eq 0 ] && { echo 0; return; }
  docker --context "$CTX" stats --no-stream --format '{{.MemUsage}}' "$@" 2>/dev/null |
    awk '{v=$1; if (v ~ /GiB/) {sub("GiB","",v); v*=1024} else if (v ~ /MiB/) sub("MiB","",v); else v=0; s+=v}
         END {print int(s)}'
}

status() {
  printf '%-8s %-9s %8s  %s\n' STACK STATE MEMORY WHAT
  if kubectl --context "$CTX" get ns "$NS" >/dev/null 2>&1; then
    local up all ids
    all=$(K get deploy,sts --no-headers 2>/dev/null | wc -l | tr -d ' ')
    up=$(K get deploy,sts -o jsonpath='{range .items[*]}{.status.readyReplicas}{"\n"}{end}' | grep -c '^[1-9]' || true)
    ids=$(docker --context "$CTX" ps -q --filter "name=_${NS}_")
    printf '%-8s %-9s %6s MB  %s\n' edc012 "$up/$all" "$(mem $ids)" \
      "Tractus-X EDC 0.12.3, umbrella 26.06.01 (k8s namespace $NS)"
  else
    printf '%-8s %-9s %8s  %s\n' edc012 absent - "namespace $NS not installed (setup/orbstack-umbrella.sh install)"
  fi
  local ids n
  ids=$(docker --context "$CTX" ps -q --filter label=com.docker.compose.project=tx-edc10)
  n=$(echo "$ids" | grep -c . || true)
  printf '%-8s %-9s %6s MB  %s\n' edc10 "$n up" "$(mem $ids)" "Tractus-X EDC 1.0 Industry Core (compose tx-edc10)"
  echo
  echo "Not managed here (shown only):"
  docker --context "$CTX" compose ls -a --format json 2>/dev/null |
    python3 -c 'import json,sys
for p in json.load(sys.stdin):
    if p["Name"] != "tx-edc10": print("  compose %-32s %s" % (p["Name"], p["Status"]))' || true
  for c in $(kind get clusters 2>/dev/null); do
    printf '  kind    %-32s %s\n' "$c" "$(docker --context "$CTX" inspect -f '{{.State.Status}}' "$c-control-plane" 2>/dev/null || echo '?')"
  done
  kubectl --context "$CTX" get ns --no-headers 2>/dev/null |
    awk -v ns="$NS" '$1 !~ /^(default|kube-|ingress-nginx)/ && $1 != ns {print "  k8s     namespace " $1}'
}

stop_edc012() {
  for d in "${UMBRELLA_STATELESS[@]}"; do
    local r; r=$(K get deploy "$d" -o jsonpath='{.spec.replicas}' 2>/dev/null) || { echo "skip $d (not found)"; continue; }
    [ "$r" -gt 0 ] && K annotate deploy "$d" --overwrite "$ANNOTATION=$r" >/dev/null
    K scale deploy "$d" --replicas=0 >/dev/null && echo "stopped $d"
  done
  echo "Kept running: vaults, Postgres, IdentityHubs, IssuerService, BDRS (state lives there)."
}

start_edc012() {
  for d in "${UMBRELLA_STATELESS[@]}"; do
    local r; r=$(K get deploy "$d" -o jsonpath="{.metadata.annotations.${ANNOTATION//./\\.}}" 2>/dev/null) || continue
    K scale deploy "$d" --replicas="${r:-1}" >/dev/null && echo "starting $d ($r)"
  done
  for d in "${UMBRELLA_STATELESS[@]}"; do K rollout status deploy "$d" --timeout=600s >/dev/null && echo "ready $d"; done
  # a restarted data plane registers with its control plane only after a while; transfers fail until then
  local who n
  for who in provider consumer; do
    printf 'waiting for the %s data plane ' "$who"
    for n in $(seq 1 40); do
      if curl -sf -m 3 -H 'X-Api-Key: password' \
           "http://$who.intranet/connector/management/v3/dataplanes" 2>/dev/null | grep -q AVAILABLE; then
        echo ok; continue 2
      fi
      printf .; sleep 3
    done
    echo " not seen (no /etc/hosts entry for $who.intranet, or still starting)"
  done
}

stop_edc10()  { (cd "$EDC10_DIR" && ./stack.sh down); }
start_edc10() {
  (cd "$EDC10_DIR" && ./stack.sh up && ./ichub.sh up)
  echo "Next: tools/sync-secrets.sh in the onboarding collection (the STS secret is new)."
}

case "${1:-status}" in
  status) status ;;
  start|stop)
    case "${2:-}" in
      edc012|edc10) "$1_$2" ;;
      *) echo "usage: $0 $1 edc012|edc10" >&2; exit 2 ;;
    esac ;;
  *) sed -n '2,19p' "$0"; exit 2 ;;
esac
