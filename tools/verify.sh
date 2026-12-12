#!/bin/sh
# Rebuild every image in src/ and check it against its ROM.
cd "$(dirname "$0")/.." || exit 1
fail=0
for d in src/*/; do
    img=$(basename "$d")
    [ -f "$d/image.asm" ] || continue
    for r in "1000 4FFF" "FE00 FFFF"; do
        set -- $r
        if ! python3 -I tools/verify_one.py "$d/image.asm" "build/$img.bin" "$1" "$2"; then
            fail=1
        fi
    done
done
echo
for d in src/*/deadcode.txt; do
  [ -f "$d" ] || continue
  img=build/$(basename $(dirname $d)).bin
  echo "deadness regression, $(basename $(dirname $d)):"
  python3 -I tools/checkdead.py "$img" "$d" || fail=1
done

echo
[ $fail -eq 0 ] && echo "all checks pass: byte identical, dead code still dead"
exit $fail

echo
for d in src/*/deadcode.txt; do
  [ -f "$d" ] || continue
  img=build/$(basename $(dirname $d)).bin
  echo "deadness regression, $(basename $(dirname $d)):"
  python3 -I tools/checkdead.py "$img" "$d" || exit 1
done
