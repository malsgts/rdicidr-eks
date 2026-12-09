#!/usr/bin/env bash
# Run the passive baseline against only the rdicidr container.
set -euo pipefail
image="${1:?usage: zap-baseline.sh IMAGE REPORT_DIRECTORY}"
report_dir="${2:?report directory required}"
zap_image="ghcr.io/zaproxy/zaproxy:stable@sha256:d0fa70b1d435b883ed66ab97f8b50a5406dc75e9fbaeef80a8884293c8f9437c"
network="rdicidr-zap-$$"
target="rdicidr-target-$$"
mkdir -p "$report_dir"
report_dir="$(cd "$report_dir" && pwd)"
docker pull "$zap_image"
docker network create --internal "$network" >/dev/null
trap 'docker rm -f "$target" >/dev/null 2>&1 || true; docker network rm "$network" >/dev/null' EXIT
docker run -d --name "$target" --network "$network" --network-alias rdicidr --read-only --tmpfs /tmp:rw,nosuid,nodev,noexec,size=16m,mode=1777 --sysctl net.ipv4.ip_unprivileged_port_start=443 --security-opt no-new-privileges --cap-drop=ALL "$image" >/dev/null
# The scanner user writes reports into this dedicated directory.
chmod 0777 "$report_dir"
docker run --rm --network "$network" -v "$report_dir:/zap/wrk:rw" "$zap_image" \
  zap-baseline.py -t http://rdicidr:443 -m 1 -T 5 -I -J baseline.json -r baseline.html
# Require evidence that the target responded; warnings remain visible for triage.
jq -e 'any(.site[]?; .["@host"] == "rdicidr")' "$report_dir/baseline.json" >/dev/null
