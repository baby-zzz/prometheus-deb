#!/usr/bin/env bash
# test-systemd.sh <deb>: run as root on a throwaway machine WITH systemd (the CI runner). Checks the unit and the
# restart rules of the maintainer scripts. It installs and purges the package: never run it on a real host.
set -euo pipefail
[ "${CI:-}" = true ] || { echo "CI only" >&2; exit 1; }
deb=$(readlink -f "$1")
# the strictest case: needrestart installed and restarting services by itself (as on GitHub's runners)
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
command -v needrestart >/dev/null || apt-get install -y -qq needrestart
pid() { systemctl show -p MainPID --value prometheus.service; }
ready() { for _ in $(seq 1 30); do curl -fsS http://127.0.0.1:9090/-/ready >/dev/null 2>&1 && return 0; sleep 1; done; journalctl -u prometheus --no-pager | tail -30; return 1; }
apt-get install -y -qq "$deb"
if systemctl is-active --quiet prometheus; then echo "a first install started the service" >&2; exit 1; fi
systemd-analyze verify /usr/lib/systemd/system/prometheus.service
cp /usr/share/prometheus/examples/prometheus.yml /etc/prometheus/prometheus.yml
echo 'ARGS="--storage.tsdb.retention.time=90d"' > /etc/default/prometheus
systemctl enable --now prometheus; ready
curl -fsS http://127.0.0.1:9090/api/v1/status/flags | grep -q '"storage.tsdb.retention.time":"90d"'
systemctl reload prometheus; ready
echo "ok: the hardened unit starts, takes ARGS and reloads"
a=$(pid); apt-get install -y -qq --reinstall "$deb"; ready; b=$(pid)
[ "$a" != "$b" ] || { echo "an upgrade did not restart the running service" >&2; exit 1; }
echo "ok: an upgrade restarts the running service"
echo 'not_a_key: 1' >> /etc/prometheus/prometheus.yml
apt-get install -y -qq --reinstall "$deb" 2>&1 | tee /tmp/upgrade.log; grep -q 'NOT restarted' /tmp/upgrade.log
[ "$(pid)" = "$b" ]; ready
echo "ok: a configuration the new version rejects leaves the old process running"
systemctl stop prometheus
apt-get install -y -qq --reinstall "$deb"
if systemctl is-active --quiet prometheus; then echo "an upgrade started a stopped service" >&2; exit 1; fi
echo "ok: an upgrade does not start a stopped service"
apt-get purge -y -qq prometheus; [ -n "$(ls -A /var/lib/prometheus)" ]
echo SYSTEMD TESTS PASSED
