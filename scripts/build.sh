#!/usr/bin/env bash
# build.sh <version> <revision> <workdir>: packages the tarballs that fetch-verify.sh put into <workdir>/src as
# prometheus_<version>-1babyzzz<revision>_<arch>.deb in <workdir>/out. No compilation.
set -euo pipefail
v="$1"; rev="$2"; work="$3"
root="$(cd "$(dirname "$0")/.." && pwd)"
. "$root/config.env"
mkdir -p "$work/out"; work=$(cd "$work" && pwd)
ver="$v-1babyzzz$rev"
for arch in $ARCHES; do
  d="$work/pkgroot-$arch"; x="$work/x-$arch"; rm -rf "$d" "$x"
  mkdir -p "$x" "$d/DEBIAN" "$d/usr/bin" "$d/usr/lib/systemd/system" "$d/usr/share/doc/prometheus" "$d/usr/share/prometheus/examples" "$d/etc/needrestart/conf.d"
  tar -xzf "$work/src/prometheus-$v.linux-$arch.tar.gz" -C "$x" --strip-components=1 --no-same-owner
  for f in prometheus promtool prometheus.yml LICENSE NOTICE; do [ -f "$x/$f" ] || { echo "unexpected tarball layout: no $f" >&2; exit 1; }; done
  install -m 0755 "$x/prometheus" "$x/promtool" "$d/usr/bin/"
  # The host's /etc/prometheus/prometheus.yml belongs to the host: the stock file ships as an example only, so an
  # upgrade can never replace it or stop at a conffile question.
  install -m 0644 "$x/prometheus.yml" "$d/usr/share/prometheus/examples/prometheus.yml"
  install -m 0644 "$x/NOTICE" "$d/usr/share/doc/prometheus/NOTICE"
  install -m 0644 "$x/LICENSE" "$d/usr/share/doc/prometheus/copyright"
  cat >> "$d/usr/share/doc/prometheus/copyright" <<'C'

---
This package repackages the official Prometheus release from https://github.com/prometheus/prometheus/releases
without changes to the binaries (https://github.com/baby-zzz/prometheus-deb). It is not made or endorsed by the
Prometheus project. Prometheus is released under the Apache License 2.0 (above); see NOTICE for bundled components.
Source: https://github.com/prometheus/prometheus
C
  install -m 0644 "$root/packaging/README.Debian" "$d/usr/share/doc/prometheus/README.Debian"
  install -m 0644 "$root/packaging/prometheus.service" "$d/usr/lib/systemd/system/prometheus.service"
  install -m 0644 "$root/packaging/needrestart.conf" "$d/etc/needrestart/conf.d/prometheus.conf"
  echo /etc/needrestart/conf.d/prometheus.conf > "$d/DEBIAN/conffiles"
  for s in postinst prerm postrm; do install -m 0755 "$root/packaging/$s" "$d/DEBIAN/$s"; done
  size=$(du -sk "$d/usr" | cut -f1)
  cat > "$d/DEBIAN/control" <<C
Package: prometheus
Version: $ver
Architecture: $arch
Maintainer: Baby Zzz's APT Repository <apt@babyzzz.app>
Installed-Size: $size
Section: net
Priority: optional
Depends: adduser
Recommends: ca-certificates
Homepage: https://prometheus.io/
Description: Prometheus $v monitoring system and time series database (official binary)
 Prometheus and promtool repackaged from the official release tarball after
 its checksum and GitHub's release attestation were verified. Ships a
 hardened prometheus.service. A first install starts nothing; an upgrade
 restarts a running Prometheus once promtool accepts its configuration.
 See /usr/share/doc/prometheus/README.Debian.
C
  find "$d" -type d -exec chmod 0755 {} +
  dpkg-deb --root-owner-group -Zxz --build "$d" "$work/out/prometheus_${ver}_${arch}.deb"
  rm -rf "$x"
done
ls -l "$work/out"
