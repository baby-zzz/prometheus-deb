#!/usr/bin/env bash
# test-install.sh <expected-version>: run as root in a clean Ubuntu container (no systemd) with the .deb in /debs.
set -euo pipefail
exp="$1"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
deb=$(ls /debs/prometheus_*_"$(dpkg --print-architecture)".deb)
apt-get install -y -qq curl >/dev/null
apt-get install -y -qq --no-install-recommends "$deb"
dpkg -s prometheus | grep -E '^(Package|Version|Architecture|Depends):'
prometheus --version | head -1 | grep -F "version $exp "
promtool --version | head -1 | grep -F "version $exp "
[ "$(command -v prometheus)" = /usr/bin/prometheus ]
[ "$(stat -c '%U:%G %a' /var/lib/prometheus)" = "prometheus:prometheus 755" ]
[ "$(getent passwd prometheus | cut -d: -f7)" = /usr/sbin/nologin ]
[ ! -e /etc/prometheus/prometheus.yml ]
if pgrep -x prometheus >/dev/null; then echo "a first install started prometheus" >&2; exit 1; fi
echo "ok: files, user, data directory, nothing started, no configuration written"

# it runs as the service user, scrapes itself and answers a query
cp /usr/share/prometheus/examples/prometheus.yml /etc/prometheus/prometheus.yml
sed -i 's/scrape_interval: 15s/scrape_interval: 1s/' /etc/prometheus/prometheus.yml
echo '# host-marker-123' >> /etc/prometheus/prometheus.yml
promtool check config /etc/prometheus/prometheus.yml
runuser -u prometheus -- /usr/bin/prometheus --config.file=/etc/prometheus/prometheus.yml --storage.tsdb.path=/var/lib/prometheus --web.listen-address=127.0.0.1:9090 >/tmp/p.log 2>&1 &
ok=
for _ in $(seq 1 30); do
  if curl -fsS 'http://127.0.0.1:9090/api/v1/query?query=up' 2>/dev/null | grep -q '"value":\[[0-9.]*,"1"\]'; then ok=1; break; fi
  sleep 1
done
[ -n "$ok" ] || { tail -20 /tmp/p.log; echo "prometheus did not scrape itself" >&2; exit 1; }
pkill -x prometheus; wait || true
echo "ok: runs as user prometheus, scrapes and answers"

# reinstall, remove and purge keep the host's files
sum=$(sha256sum /etc/prometheus/prometheus.yml)
apt-get install -y -qq --reinstall --no-install-recommends "$deb" >/dev/null
[ "$(sha256sum /etc/prometheus/prometheus.yml)" = "$sum" ]
apt-get purge -y -qq prometheus >/dev/null
[ "$(sha256sum /etc/prometheus/prometheus.yml)" = "$sum" ] && [ -n "$(ls -A /var/lib/prometheus)" ] && getent passwd prometheus >/dev/null
[ ! -e /usr/bin/prometheus ]
echo "ok: upgrade and purge keep the configuration, the data and the user"
echo PROMETHEUS TESTS PASSED
