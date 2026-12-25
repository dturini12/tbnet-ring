#!/bin/bash
# SPDX-License-Identifier: GPL-2.0
# loss.sh INTERFACE COMMAND...: runs COMMAND (your traffic) and prints what INTERFACE received and missed meanwhile.
# Run it on both boxes at once; the README has an example.
set -euo pipefail
I=${1:?usage: loss.sh INTERFACE COMMAND...}; shift
[ $# -gt 0 ] || { echo "usage: loss.sh INTERFACE COMMAND..." >&2; exit 2; }
S=/sys/class/net/$I/statistics
[ -d "$S" ] || { echo "no interface $I" >&2; exit 1; }
now() { cat "$S/rx_packets" "$S/rx_missed_errors" "$S/rx_length_errors" "$S/rx_bytes" | tr '\n' ' '; awk '/^Tcp:/ && $2 ~ /^[0-9]/ { print $13 }' /proc/net/snmp; }
read -r p0 m0 l0 b0 r0 <<< "$(now)"; t0=$(date +%s%N)
rc=0; "$@" || rc=$?
t1=$(date +%s%N); read -r p1 m1 l1 b1 r1 <<< "$(now)"
awk -v i="$I" -v p=$((p1 - p0)) -v e=$((m1 - m0 + l1 - l0)) -v b=$((b1 - b0)) -v r=$((r1 - r0)) -v t=$((t1 - t0)) 'BEGIN {
  printf "%s: received %.1f Gb/s, %d packets, %d error frames (%.0f per million packets); this box resent %d TCP segments\n", i, b * 8 / t, p, e, p ? 1e6 * e / p : 0, r }'
exit $rc
