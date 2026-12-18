#!/usr/bin/env bash
# Taller 1 · Semana 7 · Integrante 1 (Linux). Ejecutar como usuario normal en la VM:
#   bash planificacion.sh | tee salida_linux.txt
set -u
echo "===== A1 ====="
echo "nproc: $(nproc)"
lscpu | grep -E '^CPU\(s\)|per core|per socket'
echo "loadavg: $(cat /proc/loadavg)   (carga de 1 min = primer número)"

echo "===== A2 · vmstat 1 5 (mirar r, in, cs) ====="
vmstat 1 5

echo "===== A3 · sleep vs yes ====="
sleep 60 & S=$!
yes > /dev/null & Y=$!
sleep 5
echo "-- sleep:"; grep ctxt /proc/$S/status
echo "-- yes:";   grep ctxt /proc/$Y/status
kill $Y $S 2>/dev/null; wait 2>/dev/null

echo "===== B1/B2 · tres yes en el cocinero 0 ====="
for i in 1 2 3; do taskset -c 0 yes > /dev/null & done
sleep 1
ps -o pid,psr,pcpu,comm -C yes
top -b -n 2 -d 3 | grep -w yes | tail -3

echo "===== B3 · duración del turno ====="
P=$(pgrep -n yes)
a=$(awk '/^nonvol/{print $2}' /proc/$P/status); sleep 5
b=$(awk '/^nonvol/{print $2}' /proc/$P/status)
inv=$(( (b - a) / 5 ))
echo "involuntarios/s: $inv"
[ "$inv" -gt 0 ] && echo "turno ≈ (1/3)/$inv s = $(awk -v n="$inv" 'BEGIN{printf "%.2f", 1000/3/n}') ms"
vmstat 1 3
pkill -x yes; sleep 1

echo "===== RETO · nproc + 1 yes sin afinidad ====="
N=$(( $(nproc) + 1 ))
echo "predicción: cada yes ≈ $(awk -v n="$(nproc)" 'BEGIN{printf "%.1f", 100*n/(n+1)}') %, r ≈ $N"
for i in $(seq $N); do yes > /dev/null & done
sleep 1
top -b -n 2 -d 3 | grep -w yes | tail -$N
vmstat 1 3
pkill -x yes
echo "===== FIN ====="
