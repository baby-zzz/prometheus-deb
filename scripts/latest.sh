#!/usr/bin/env bash
# Prints the newest release of PROMETHEUS_SERIES from prometheus/prometheus (without the leading v; no drafts, no
# pre-releases). Needs gh with GH_TOKEN.
set -euo pipefail
cd "$(dirname "$0")/.."
. ./config.env
gh api 'repos/prometheus/prometheus/releases?per_page=100' --jq '.[]|select(.draft==false and .prerelease==false)|.tag_name' | python3 -I -c '
import re, sys
pat = re.compile(r"v(" + re.escape(sys.argv[1]) + r"\.\d+)")
v = [m.group(1) for m in map(pat.fullmatch, sys.stdin.read().split()) if m]
if not v: sys.exit("no release in series " + sys.argv[1])
print(max(v, key=lambda s: tuple(int(p) for p in s.split("."))))' "$PROMETHEUS_SERIES"
