#!/usr/bin/env bash
# Sample an existing shell without launching applications or changing its state.
set -euo pipefail
pid=${1:?Pass the Mirai Quickshell PID shown by mirai status}
[[ $pid =~ ^[0-9]+$ && -r /proc/$pid/stat ]]
read -r comm <"/proc/$pid/comm"
[[ $comm == quickshell || $comm == qs ]] || exit 1
ticks=$(getconf CLK_TCK)
cpu_ticks() { awk '{print $14+$15}' "/proc/$pid/stat"; }
start=$(cpu_ticks)
sleep 10
end=$(cpu_ticks)
awk -v elapsed="$((end-start))" -v ticks="$ticks" 'BEGIN {printf "Average CPU over 10 seconds  %.2f%%\n", elapsed * 10 / ticks}'
grep -E '^(VmRSS|Threads):' "/proc/$pid/status"
