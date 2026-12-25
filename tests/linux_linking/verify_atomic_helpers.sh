#!/usr/bin/env bash
# Check the archive's symbol definitions, member names and member order.
set -euo pipefail
export LC_ALL=C

readelf=$(rlocation "$1")
archive=$(rlocation "$2")

orders=(relax acq rel acq_rel sync)
for op in cas swp ldadd ldclr ldeor ldset; do
  for size in 1 2 4 8 16; do
    if [[ "$size" == 16 && "$op" != cas ]]; then
      continue
    fi
    for i in "${!orders[@]}"; do
      printf 'lse_%s_%d_%d __aarch64_%s%d_%s FUNC GLOBAL\n' \
        "$op" "$size" "$((i + 1))" "$op" "$size" "${orders[i]}"
    done
  done
done > "$TEST_TMPDIR/expected"

"$readelf" --wide --symbols "$archive" | awk '
  NR == FNR {
    expected[$2] = 1
    next
  }
  /^File: / {
    member = $0
    sub(/^.*\(/, "", member)
    sub(/(\.pic)?\.o\)$/, "", member)
  }
  $1 !~ /^[[:digit:]]+:$/ || $7 == "UND" || $5 == "LOCAL" { next }
  member ~ /^lse_/ || $8 in expected {
    print member, $8, $4, $5
  }
' "$TEST_TMPDIR/expected" - > "$TEST_TMPDIR/actual"

diff -u "$TEST_TMPDIR/expected" "$TEST_TMPDIR/actual"
