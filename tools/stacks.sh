#!/usr/bin/env bash
# Start and stop the local dataspace stacks one by one (OrbStack).
#
#   tools/stacks.sh status [<stack>]    what runs, with memory and the OrbStack limit (all stacks, or one)
#   tools/stacks.sh stop  <stack>       stop one stack
#   tools/stacks.sh start <stack>       start it again (checks host ports and memory first; FORCE=1 skips the memory check)
#
# Stacks:
#   edc012   Tractus-X EDC 0.12.3, umbrella 26.06.01 on OrbStack Kubernetes (namespace "umbrella").
#            The vaults run in dev mode (in memory), the connectors' Postgres has no volume and BDRS keeps its
#            directory in memory: stopping those would wipe the stack. So "stop" scales only the stateless pods to 0
#            (registry, control and data planes, data backend) and keeps the vaults, Postgres, IdentityHubs,
#            IssuerService and BDRS. "start" scales them back. Nothing has to be seeded again. Its ingress
#            controller (namespace ingress-nginx) stops and starts with it: it holds localhost:80 and :443.
#   edc10    Tractus-X EDC 1.0 Industry Core: docker compose project "tractus-x-edc-1-0" (edc-1.0-stack, with the ICHub).
#            Its runtimes keep everything in memory, so "stop" removes the containers and "start" builds the
#            stack again (stack.sh up, ichub.sh up: about 3 minutes). Then run tools/sync-secrets.sh in the
#            onboarding collection.
#   mvhd     Minimum Viable Health Dataspace v2 (EHDS): docker compose project "minimumviablehealthdataspacev2",
#            the containers of its main checkout (MVHD_DIR, found from the containers). "stop" and "start" keep the
#            containers and volumes (Vault unseals itself on start): like OrbStack's Stop / Start on the group.
#            The first start, or after a reset, is scripts/bootstrap-jad.sh in MVHD_DIR (pulls, builds, seeds).
#            Needs localhost:80 and :10013, so stop edc012 and edc10 first.
#   simpl    the kind cluster "simpl" (containers simpl-control-plane, simpl-dns, simpl-ingress-443). Stopped
#            containers keep their data. Needs about 20 GB (stop the others first); simpl-ingress-443 needs
#            localhost:443 (stop edc012).
#
# Not managed, never touched: the k8s namespace health-dataspace, other compose projects and kind clusters.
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
INGRESS=(-n ingress-nginx deploy/ingress-nginx-controller)
MVHD_PROJECT=minimumviablehealthdataspacev2
MVHD_FILES=(-f docker-compose.yml -f docker-compose.jad.yml -f docker-compose.live.yml)   # as bootstrap-jad.sh
SIMPL=(simpl-control-plane simpl-dns simpl-ingress-443)
# memory a start needs, in MB (measured or from the projects' docs)
need() { case $1 in edc012) echo 1700 ;; edc10) echo 4500 ;; mvhd) echo 8000 ;; simpl) echo 20000 ;; esac; }

D() { docker --context "$CTX" "$@"; }
K() { kubectl --context "$CTX" -n "$NS" "$@"; }
mvhd_dir() {
  [ -n "${MVHD_DIR:-}" ] && { echo "$MVHD_DIR"; return; }
  D inspect -f '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' health-dataspace-controlplane 2>/dev/null || true
}
MV() { (cd "$(mvhd_dir)" && D compose -p "$MVHD_PROJECT" "${MVHD_FILES[@]}" "$@"); }

mem() {  # sum the memory of the given containers, in MB
  [ $# -eq 0 ] && { echo 0; return; }
  D stats --no-stream --format '{{.MemUsage}}' "$@" 2>/dev/null |
    awk '{v=$1; if (v ~ /GiB/) {sub("GiB","",v); v*=1024} else if (v ~ /MiB/) sub("MiB","",v); else v=0; s+=v}
         END {print int(s)}'
}
limit() { orb config get memory_mib 2>/dev/null || echo 0; }
used()  { mem $(D ps -q); }

compose_ports() {  # host ports a compose stack publishes, from its config (nothing is started)
  python3 -c 'import json,sys
d=json.load(sys.stdin); out=set()
for s in d.get("services",{}).values():
    for p in s.get("ports") or []:
        if p.get("published"): out.add(int(str(p["published"]).split("-")[0]))
print(" ".join(map(str,sorted(out))))'
}
in_use() { nc -z -G 1 127.0.0.1 "$1" >/dev/null 2>&1; }
who_has() {  # which container or stack holds a host port
  local c
  c=$(D ps --filter "publish=$1" --format '{{.Names}} ({{.Label "com.docker.compose.project"}})' | head -1)
  if [ -n "$c" ]; then echo "$c"
  elif [ "$1" = 80 ] || [ "$1" = 443 ]; then echo "edc012's ingress-nginx: tools/stacks.sh stop edc012"
  else lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null | awk 'NR==2{print $1}'
  fi
}
check_ports() {  # check_ports <stack> <ports...>: refuse if one is taken
  local stack=$1 busy=() p; shift
  for p in "$@"; do in_use "$p" && busy+=("$p"); done
  [ ${#busy[@]} -eq 0 ] && return 0
  echo "Cannot start $stack: these host ports are in use:" >&2
  for p in "${busy[@]}"; do echo "  $p  ($(who_has "$p"))" >&2; done
  return 1
}
check_memory() {
  local stack=$1 l u
  l=$(limit); [ "$l" -gt 0 ] || return 0
  u=$(used)
  if [ $((u + $(need "$stack"))) -gt "$l" ] && [ "${FORCE:-}" != 1 ]; then
    echo "Cannot start $stack: it needs about $(need "$stack") MB, OrbStack has $l MB and $u MB are in use." >&2
    echo "Stop another stack first (tools/stacks.sh status), or FORCE=1 to start anyway." >&2
    return 1
  fi
}

status() {
  printf '%-8s %-10s %8s  %s\n' STACK STATE MEMORY WHAT
  if kubectl --context "$CTX" get ns "$NS" >/dev/null 2>&1; then
    local up all ids
    all=$(K get deploy,sts --no-headers 2>/dev/null | wc -l | tr -d ' ')
    up=$(K get deploy,sts -o jsonpath='{range .items[*]}{.status.readyReplicas}{"\n"}{end}' | grep -c '^[1-9]' || true)
    ids=$(D ps -q --filter "name=_${NS}_")
    printf '%-8s %-10s %6s MB  %s\n' edc012 "$up/$all" "$(mem $ids)" "Tractus-X EDC 0.12.3, umbrella 26.06.01 (k8s namespace $NS)"
  else
    printf '%-8s %-10s %8s  %s\n' edc012 absent - "namespace $NS not installed (tools/orbstack-umbrella.sh install)"
  fi
  local ids n all
  ids=$(D ps -q --filter label=com.docker.compose.project=tractus-x-edc-1-0)
  n=$(echo "$ids" | grep -c . || true)
  printf '%-8s %-10s %6s MB  %s\n' edc10 "$n up" "$(mem $ids)" "Tractus-X EDC 1.0 Industry Core (compose tractus-x-edc-1-0)"
  if [ -n "$(mvhd_dir)" ]; then
    ids=$(D ps -q --filter label=com.docker.compose.project=$MVHD_PROJECT --filter "label=com.docker.compose.project.working_dir=$(mvhd_dir)")
    n=$(echo "$ids" | grep -c . || true)
    printf '%-8s %-10s %6s MB  %s\n' mvhd "$n up" "$(mem $ids)" "Health Dataspace v2 (compose $MVHD_PROJECT)"
  else
    printf '%-8s %-10s %8s  %s\n' mvhd absent - "no MVHD containers (scripts/bootstrap-jad.sh in the MVHD checkout)"
  fi
  n=0; all=0; ids=""
  for c in "${SIMPL[@]}"; do
    D inspect "$c" >/dev/null 2>&1 || continue
    all=$((all + 1))
    [ "$(D inspect -f '{{.State.Running}}' "$c")" = true ] && { n=$((n + 1)); ids="$ids $c"; }
  done
  if [ "$all" -gt 0 ]; then
    printf '%-8s %-10s %6s MB  %s\n' simpl "$n/$all up" "$(mem $ids)" "kind cluster simpl (context kind-simpl)"
  else
    printf '%-8s %-10s %8s  %s\n' simpl absent - "no kind cluster simpl"
  fi
  echo
  echo "OrbStack: $(used) MB of $(limit) MB in use"
  echo
  echo "Not managed here (shown only):"
  D compose ls -a --format json 2>/dev/null |
    python3 -c 'import json,sys
for p in json.load(sys.stdin):
    if p["Name"] not in ("tractus-x-edc-1-0", "'$MVHD_PROJECT'"): print("  compose %-32s %s" % (p["Name"], p["Status"]))' || true
  for c in $(kind get clusters 2>/dev/null); do
    [ "$c" = simpl ] && continue
    printf '  kind    %-32s %s\n' "$c" "$(D inspect -f '{{.State.Status}}' "$c-control-plane" 2>/dev/null || echo '?')"
  done
  kubectl --context "$CTX" get ns --no-headers 2>/dev/null |
    awk -v ns="$NS" '$1 !~ /^(default|kube-|ingress-nginx)/ && $1 != ns {print "  k8s     namespace " $1}'
}

# --- edc012 ---------------------------------------------------------------------------------------------------------
stop_edc012() {
  for d in "${UMBRELLA_STATELESS[@]}"; do
    local r; r=$(K get deploy "$d" -o jsonpath='{.spec.replicas}' 2>/dev/null) || { echo "skip $d (not found)"; continue; }
    [ "$r" -gt 0 ] && K annotate deploy "$d" --overwrite "$ANNOTATION=$r" >/dev/null
    K scale deploy "$d" --replicas=0 >/dev/null && echo "stopped $d"
  done
  kubectl --context "$CTX" scale "${INGRESS[@]}" --replicas=0 >/dev/null
  kubectl --context "$CTX" -n ingress-nginx wait --for=delete pod -l app.kubernetes.io/component=controller --timeout=120s \
    >/dev/null 2>&1 || true
  echo "stopped ingress-nginx (localhost:80, :443 free)"
  echo "Kept running: vaults, Postgres, IdentityHubs, IssuerService, BDRS (state lives there)."
}

start_edc012() {
  local p c
  for p in 80 443; do   # OrbStack may hold them for our own ingress a little longer; only other containers count
    c=$(D ps --filter "publish=$p" --format '{{.Names}} ({{.Label "com.docker.compose.project"}})' | head -1)
    [ -z "$c" ] || { echo "Cannot start edc012: localhost:$p is used by $c" >&2; return 1; }
  done
  check_memory edc012
  kubectl --context "$CTX" scale "${INGRESS[@]}" --replicas=1 >/dev/null
  kubectl --context "$CTX" rollout status "${INGRESS[@]}" --timeout=180s >/dev/null && echo "ready ingress-nginx"
  for d in "${UMBRELLA_STATELESS[@]}"; do
    local r; r=$(K get deploy "$d" -o jsonpath="{.metadata.annotations.${ANNOTATION//./\\.}}" 2>/dev/null) || continue
    K scale deploy "$d" --replicas="${r:-1}" >/dev/null && echo "starting $d (${r:-1})"
  done
  for d in "${UMBRELLA_STATELESS[@]}"; do K rollout status deploy "$d" --timeout=600s >/dev/null && echo "ready $d"; done
  # The control plane checks its data plane about once a minute and keeps the last state in Postgres. Right after a
  # restart the stored state still says AVAILABLE, and a transfer meets "No dataplane found" until a check made after
  # the restart says AVAILABLE again. So wait for state AVAILABLE with a stateTimestamp after the pods were ready.
  local who n since
  since=$(( $(date +%s) * 1000 ))
  for who in provider consumer; do
    printf 'waiting for the %s data plane (checked about once a minute) ' "$who"
    for n in $(seq 1 60); do
      if curl -sf -m 3 -H 'X-Api-Key: password' "http://$who.intranet/connector/management/v3/dataplanes" 2>/dev/null |
           python3 -c 'import json,sys; sys.exit(0 if any(d.get("state") == "AVAILABLE" and d.get("stateTimestamp", 0) > int(sys.argv[1])
                       for d in json.load(sys.stdin)) else 1)' "$since"; then
        echo ok; continue 2
      fi
      printf .; sleep 3
    done
    echo " not seen (no /etc/hosts entry for $who.intranet, or still starting)"
  done
  # the first DSP exchange after a restart is slow (credentials, DID resolution, JIT): do one catalog request now
  printf 'warming up: catalog request from the consumer to the provider '
  for n in $(seq 1 20); do
    if curl -sf -m 30 -X POST -H 'X-Api-Key: password' -H 'Content-Type: application/json' \
         -d '{"@context":{"@vocab":"https://w3id.org/edc/v0.0.1/ns/"},"@type":"CatalogRequest",
              "counterPartyAddress":"http://provider.local/connector/api/v1/dsp/2025-1",
              "counterPartyId":"did:web:provider.local:identityhub:BPNL000000000001",
              "protocol":"dataspace-protocol-http:2025-1"}' \
         http://consumer.intranet/connector/management/v3/catalog/request >/dev/null 2>&1; then
      echo ok; return 0
    fi
    printf .; sleep 3
  done
  echo " no answer yet; the first run may be slow"
}

# --- edc10 ----------------------------------------------------------------------------------------------------------
stop_edc10()  { (cd "$EDC10_DIR" && ./stack.sh down); }
start_edc10() {
  if [ -n "$(D ps -q --filter label=com.docker.compose.project=tractus-x-edc-1-0)" ]; then
    echo "edc10 is running already; to rebuild it: stop edc10, then start edc10"; return 0
  fi
  # shellcheck disable=SC2046
  check_ports edc10 $(cd "$EDC10_DIR" && D compose -p tractus-x-edc-1-0 --profile '*' -f docker-compose.yml config --format json | compose_ports)
  check_memory edc10
  (cd "$EDC10_DIR" && ./stack.sh up && ./ichub.sh up)
  echo "Next: tools/sync-secrets.sh in the onboarding collection (the STS secret is new)."
}

# --- mvhd -----------------------------------------------------------------------------------------------------------
need_mvhd() {
  [ -n "$(mvhd_dir)" ] || { echo "No MVHD containers. Run scripts/bootstrap-jad.sh in the MVHD checkout first (or set MVHD_DIR)." >&2; exit 1; }
}
stop_mvhd() { need_mvhd; MV stop; echo "MVHD stopped; containers and volumes kept."; }
start_mvhd() {
  need_mvhd
  if [ -n "$(D ps -q --filter label=com.docker.compose.project=$MVHD_PROJECT --filter "label=com.docker.compose.project.working_dir=$(mvhd_dir)")" ]; then
    echo "mvhd is (partly) running already: tools/stacks.sh status"; return 0
  fi
  # shellcheck disable=SC2046
  check_ports mvhd $(MV config --format json | compose_ports)
  check_memory mvhd
  MV start
  printf 'waiting for the control plane '
  local n
  for n in $(seq 1 40); do
    [ "$(D inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' health-dataspace-controlplane 2>/dev/null)" \
      = healthy ] && { echo ok; break; }
    printf .; sleep 3
  done
  echo; (cd "$(mvhd_dir)" && ./scripts/bootstrap-jad.sh --status) || true
}

# --- simpl ----------------------------------------------------------------------------------------------------------
stop_simpl() { D stop "${SIMPL[@]}" >/dev/null && echo "simpl stopped (${SIMPL[*]}); data kept."; }
start_simpl() {
  check_memory simpl
  D start simpl-control-plane simpl-dns >/dev/null
  if in_use 443; then
    echo "simpl-ingress-443 not started: localhost:443 is held by $(who_has 443). The cluster runs;"
    echo "  its HTTPS on localhost:443 does not. Free 443 first, then: docker start simpl-ingress-443"
  else
    D start simpl-ingress-443 >/dev/null
  fi
  printf 'waiting for the node '
  local n
  for n in $(seq 1 40); do
    kubectl --context kind-simpl get nodes --no-headers 2>/dev/null | grep -q ' Ready' && { echo ok; break; }
    printf .; sleep 3
  done
  kubectl --context kind-simpl get nodes 2>/dev/null || true
}

STACKS="edc012|edc10|mvhd|simpl"
usage() { echo "usage: $0 status [$STACKS] | start <$STACKS> | stop <$STACKS> | help" >&2; }

case "${1:-status}" in
  status)
    case "${2:-}" in
      "") status ;;
      edc012|edc10|mvhd|simpl)          # one stack: its row and OrbStack's memory
        status | awk -v s="$2" 'NR == 1 || $1 == s || /^OrbStack:/' ;;
      *) echo "unknown stack: $2" >&2; usage; exit 2 ;;
    esac ;;
  start|stop)
    case "${2:-}" in
      edc012|edc10|mvhd|simpl) "$1_$2" ;;
      "") echo "$1 which stack?" >&2; usage; exit 2 ;;
      *) echo "unknown stack: $2" >&2; usage; exit 2 ;;
    esac ;;
  help|-h|--help) sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) echo "unknown command: $1" >&2; usage; exit 2 ;;
esac
