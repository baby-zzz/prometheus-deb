# prometheus-deb

Debian package `prometheus` (amd64, arm64) made from the **official Prometheus binary releases**, published through the signed APT repository https://baby-zzz.github.io/apt/ (repo https://github.com/baby-zzz/apt). Nothing is compiled and the binaries are unchanged. The Prometheus project publishes no APT repository, and Ubuntu 26.04 has only 2.53. This package is not made or endorsed by the Prometheus project.

- Series: `PROMETHEUS_SERIES` in `config.env` (3.13, the long-term support series, supported until 2027-07-31). Version `<upstream>-1babyzzz<N>`. Patch releases are packaged automatically; a new series is a deliberate change of `config.env`.
- Workflow `build` (scheduled hourly, or by hand): finds the newest release of the series; if there is no GitHub release for it here, downloads and verifies it, builds the package, tests it on native amd64 and arm64 runners and creates the GitHub release (`.deb`, `SHA256SUMS`, upstream's `sha256sums.txt`).
- Tests: `scripts/test-install.sh` in a clean `ubuntu:26.04` container (versions, user, data directory, Prometheus scrapes itself and answers a query, purge keeps the host's files) and `scripts/test-systemd.sh` on the runner (the hardened unit starts, the restart rules below).

## Verification

Prometheus publishes **no PGP signature**. `scripts/fetch-verify.sh` checks each tarball against the release's `sha256sums.txt`, and both files against GitHub's signed release attestation (`gh release verify-asset`). That proves the files are the ones `prometheus/prometheus` published under that tag and were not replaced afterwards. It does not prove how they were built: a compromised Prometheus release process would not be noticed. A release without an attestation is not packaged.

## The package

- `/usr/bin/prometheus`, `/usr/bin/promtool`, `/usr/lib/systemd/system/prometheus.service` (user `prometheus`, sandboxed, `127.0.0.1:9090`, data in `/var/lib/prometheus`; more flags in `ARGS` of `/etc/default/prometheus`).
- The host writes `/etc/prometheus/prometheus.yml`; the package never creates or changes it (example in `/usr/share/prometheus/examples`).
- A first install starts nothing. An upgrade restarts a **running** Prometheus if the new `promtool` accepts the configuration; otherwise the old process keeps running and apt prints a warning. A stopped service stays stopped. `/etc/needrestart/conf.d/prometheus.conf` keeps `needrestart` from restarting it regardless.
- Remove and purge keep the configuration, the data and the user.
- Same package name as Ubuntu's `prometheus`, so it replaces it: pin it (APT repository README).

More in `packaging/README.Debian`.

## Licence

Scripts: MIT. Prometheus: Apache License 2.0, text in the package's `/usr/share/doc/prometheus/copyright`, bundled components in `NOTICE`.
