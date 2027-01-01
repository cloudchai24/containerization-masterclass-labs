#!/bin/sh
# Sixty customers ask for the last orders at the same moment. Prints how long they waited.
# Usage, from the root of chai-counter:  sh PATH/TO/m13/rush.sh [ROUNDS]
i=0; set --  "${1:-1}"
while [ $i -lt "$1" ]; do
  curl -sS --cacert root.crt -Z --parallel-immediate --parallel-max 60 -o /dev/null -w '%{http_code} %{time_total}\n' \
    "https://localhost:8443/api/orders?customer=[1-60]" |
    awk '$1 == 200 {n++; t += $2; if ($2 > m) m = $2} END {printf "%d customers served. Average wait %.2f s, longest %.2f s\n", n, t / n, m}'
  i=$((i + 1))
done
