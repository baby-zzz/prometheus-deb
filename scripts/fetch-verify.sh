#!/usr/bin/env bash
# fetch-verify.sh <version> <outdir>: downloads the official linux tarballs and sha256sums.txt and verifies them.
# Fails closed. Needs gh (2.81 or later) with GH_TOKEN.
# Prometheus publishes no PGP signature. What is checked instead, for sha256sums.txt and for every tarball:
#   - GitHub's signed release attestation (immutable release): the file is the one prometheus/prometheus published with
#     that tag and was not replaced afterwards. It does not prove how the file was built;
#   - each tarball's sha256 against sha256sums.txt.
set -euo pipefail
v="$1"; out="$2"
root="$(cd "$(dirname "$0")/.." && pwd)"
. "$root/config.env"
repo=prometheus/prometheus
mkdir -p "$out"; cd "$out"
base="https://github.com/$repo/releases/download/v$v"
curl -fsSL --proto '=https' --retry 3 -O "$base/sha256sums.txt"
gh release verify-asset "v$v" sha256sums.txt -R "$repo" || { echo "release attestation check FAILED for sha256sums.txt" >&2; exit 1; }
for a in $ARCHES; do
  t="prometheus-$v.linux-$a.tar.gz"
  curl -fsSL --proto '=https' --retry 3 -O "$base/$t"
  want=$(awk -v n="$t" '$2==n{print $1}' sha256sums.txt)
  [[ "$want" =~ ^[0-9a-f]{64}$ ]] || { echo "$t is not listed in sha256sums.txt" >&2; exit 1; }
  echo "$want  $t" | sha256sum -c -
  gh release verify-asset "v$v" "$t" -R "$repo" || { echo "release attestation check FAILED for $t" >&2; exit 1; }
done
