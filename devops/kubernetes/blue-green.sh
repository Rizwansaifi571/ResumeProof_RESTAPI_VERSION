#!/usr/bin/env bash
# Blue-green release for MS1 on Kubernetes.
#
#   ./blue-green.sh status            show which track serves traffic
#   ./blue-green.sh deploy <image>    release <image> to the idle track, smoke-test, switch
#   ./blue-green.sh rollback          switch traffic back to the previous track
#   ./blue-green.sh retire            scale the idle track to 0 once the release is trusted
#
# Traffic only moves after the new pods pass their readiness probe AND an
# in-pod smoke test of GET /health. If the smoke test fails, the Service is
# never touched, so users keep hitting the old version.
set -euo pipefail

NS="${NAMESPACE:-resumeproof}"
SVC="ms1"

kc() { kubectl -n "$NS" "$@"; }

active_track() { kc get svc "$SVC" -o jsonpath='{.spec.selector.track}'; }
other_track() { if [ "$1" = "blue" ]; then echo green; else echo blue; fi; }

switch_to() {
  kc patch svc "$SVC" --type merge \
    -p "{\"spec\":{\"selector\":{\"app\":\"ms1\",\"track\":\"$1\"}}}"
  echo "→ Service $SVC now routes to track: $1"
}

smoke_test() {
  kc exec "deploy/ms1-$1" -c ms1 -- node -e "
    fetch('http://localhost:7002/health')
      .then(r => r.json())
      .then(j => { if (j.status !== 'ok') { console.error('unhealthy', j); process.exit(1); } console.log('smoke test ok', j); })
      .catch(e => { console.error(e.message); process.exit(1); })"
}

scale_up() {
  kc scale "deploy/ms1-$1" --replicas="${REPLICAS:-1}"
  kc rollout status "deploy/ms1-$1" --timeout="${TIMEOUT:-300s}"
}

case "${1:-status}" in
  status)
    echo "active track: $(active_track)"
    kc get deploy -l app=ms1 -o wide
    ;;

  deploy)
    IMAGE="${2:?usage: $0 deploy <image>}"
    ACTIVE="$(active_track)"
    IDLE="$(other_track "$ACTIVE")"
    echo "active=$ACTIVE idle=$IDLE · releasing $IMAGE to $IDLE"

    kc set image "deploy/ms1-$IDLE" ms1="$IMAGE"
    scale_up "$IDLE"

    if ! smoke_test "$IDLE"; then
      echo "✗ smoke test failed. Traffic stays on $ACTIVE, and $IDLE is scaled back to 0." >&2
      kc scale "deploy/ms1-$IDLE" --replicas=0
      exit 1
    fi

    switch_to "$IDLE"
    echo "✓ released. $ACTIVE stays warm for instant rollback: $0 rollback"
    ;;

  rollback)
    ACTIVE="$(active_track)"
    PREVIOUS="$(other_track "$ACTIVE")"
    echo "rolling back $ACTIVE → $PREVIOUS"
    scale_up "$PREVIOUS"
    smoke_test "$PREVIOUS"
    switch_to "$PREVIOUS"
    ;;

  retire)
    IDLE="$(other_track "$(active_track)")"
    kc scale "deploy/ms1-$IDLE" --replicas=0
    echo "idle track $IDLE scaled to 0"
    ;;

  *)
    echo "usage: $0 {status|deploy <image>|rollback|retire}" >&2
    exit 2
    ;;
esac
