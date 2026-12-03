#!/usr/bin/env bash
# Seal, verify and export the example pflow models to Lean.
#
#   tools/gen-examples.sh            regenerate models/*.verify.json and the Lean file
#   tools/gen-examples.sh --seal     also write each model's sealed CID into its @id
#   tools/gen-examples.sh --check    regenerate into a temp dir and fail on any drift
#
# Run from anywhere; paths are relative to proofs/.  Needs Go (it runs the
# pinned tools with `go run module@version`, so no local checkout is used),
# Python 3, and network access to the Go module proxy on first run.
#
# The pipeline, all with pflow's own tooling:
#   1. seal   pflow-xyz cmd/cidprobe (internal/seal: RDFC-1.0 + SHA-256,
#             CIDv1), the same sealer pflow.xyz names models with; the
#             model's @id must equal it.
#   2. verify go-pflow `pflow verify --json`: reachability, boundedness,
#             1-safety per place, deadlock-freedom, liveness, P-invariants,
#             plus any properties listed in models/<stem>.props.
#   3. export tools/pflow2lean.py writes PflowProofs/Examples/MutexNets.lean
#             (elementary nets, list search) and PflowProofs/Examples/GameNets.lean
#             (bit-encoded nets with a reachability certificate, --bits), in
#             which the kernel re-checks what step 2 reported.
set -euo pipefail

GO_PFLOW_VERSION=${GO_PFLOW_VERSION:-v0.36.0}
PFLOW_XYZ_REV=${PFLOW_XYZ_REV:-91e78dfa3511d6cfdb81bfe16d3ed2169f30fc81}
PFLOW="github.com/pflow-xyz/go-pflow/cmd/pflow@${GO_PFLOW_VERSION}"
CIDPROBE="github.com/pflow-xyz/pflow-xyz/cmd/cidprobe@${PFLOW_XYZ_REV}"

cd "$(dirname "$0")/.."
MUTEX=(models/mutex.jsonld models/mutex-renamed.jsonld models/mutex-nolock.jsonld)
OUT=PflowProofs/Examples/MutexNets.lean
GAMES=(models/tic-tac-toe.jsonld)
GAMES_OUT=PflowProofs/Examples/GameNets.lean
MODELS=("${MUTEX[@]}" "${GAMES[@]}")

mode=write
case "${1:-}" in
  --seal) mode=seal ;;
  --check) mode=check ;;
  "") ;;
  *) echo "usage: $0 [--seal|--check]" >&2; exit 2 ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/models"

# go run from a neutral directory, so the book's own go.mod is not involved.
gorun() { (cd "$work" && GOFLAGS=-mod=mod go run "$@"); }

status=0
for m in "${MODELS[@]}"; do
  stem=${m%.jsonld}
  abs="$PWD/$m"

  # 1. seal
  cid=$(gorun "$CIDPROBE" "$abs" | awk -F'\t' 'NF==2 {print $1}')
  [ -n "$cid" ] || { echo "seal failed for $m" >&2; exit 1; }
  id=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("@id",""))' "$m")
  if [ "$mode" = seal ] && [ "$id" != "$cid" ]; then
    python3 - "$m" "$cid" <<'PY'
import json, sys
path, cid = sys.argv[1], sys.argv[2]
doc = json.load(open(path))
doc = {"@context": doc["@context"], "@id": cid, **{k: v for k, v in doc.items() if k not in ("@context", "@id")}}
open(path, "w").write(json.dumps(doc, indent=2) + "\n")
PY
    id=$cid
  fi
  if [ "$id" != "$cid" ]; then
    echo "$m: @id $id but pflow seals it as $cid (run with --seal after a deliberate edit)" >&2
    exit 1
  fi
  echo "sealed   $m  $cid"

  # 2. verify (a refuted property is a finding, not a failure: it is recorded)
  props=(-p bounded -p deadlock-free -p l4-live)
  for p in $(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["places"]))' "$m"); do
    props+=(-p "$p <= 1")
  done
  if [ -f "$stem.props" ]; then
    while IFS= read -r line; do
      [ -n "$line" ] && [ "${line#\#}" = "$line" ] && props+=(-p "$line")
    done < "$stem.props"
  fi
  gorun "$PFLOW" verify "$abs" "${props[@]}" --json > "$work/$stem.verify.json" 2> "$work/verify.err" || true
  python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$work/$stem.verify.json" 2>/dev/null \
    || { echo "pflow verify failed for $m:" >&2; cat "$work/verify.err" >&2; exit 1; }
  python3 -c 'import json,sys; r=json.load(open(sys.argv[1])); print("verified %s  %d proved, %d refuted, %d unknown, %d states" % (sys.argv[2], r["proved"], r["refuted"], r["unknown"], r["state_count"]))' \
    "$work/$stem.verify.json" "$m"
  [ "$mode" = check ] || cp "$work/$stem.verify.json" "$stem.verify.json"
done

# 3. export
provenance() { echo "Generated from $*
with go-pflow ${GO_PFLOW_VERSION} (\`pflow verify\`) and pflow-xyz @ ${PFLOW_XYZ_REV:0:12} (\`cmd/cidprobe\`)."; }
export_all() {  # $1: directory the models are read from; $2, $3: output files
  python3 tools/pflow2lean.py --out "$2" --provenance "$(provenance "${MUTEX[@]}")" \
    "${MUTEX[@]/#/$1/}"
  python3 tools/pflow2lean.py --bits --namespace Games --out "$3" \
    --provenance "$(provenance "${GAMES[@]}")" "${GAMES[@]/#/$1/}"
}
if [ "$mode" = check ]; then
  for m in "${MODELS[@]}"; do
    cp "$m" "$work/models/"
    stem=${m%.jsonld}
    [ -f "$stem.auto.json" ] && cp "$stem.auto.json" "$work/models/"
  done
  export_all "$work" "$work/out.lean" "$work/games.lean"
  for m in "${MODELS[@]}"; do
    stem=${m%.jsonld}
    diff -u "$stem.verify.json" "$work/$stem.verify.json" || status=1
  done
  diff -u "$OUT" "$work/out.lean" || status=1
  diff -u "$GAMES_OUT" "$work/games.lean" || status=1
  [ $status = 0 ] && echo "no drift"
  exit $status
fi
export_all . "$OUT" "$GAMES_OUT"
echo "wrote    $OUT $GAMES_OUT"
