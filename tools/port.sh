#!/bin/sh
# Port one image from the reference: names, commentary, build file, verify.
#
# Everything here is derived.  The hand-written inputs are the reference's
# symbols.txt and notes.txt; this script moves them onto another image and
# checks the result still assembles to the ROM byte for byte.
set -e
img=$1
ref=${2:-sc430930}
[ -n "$img" ] || { echo "usage: port.sh <image> [reference]" >&2; exit 2; }
d=src/$img
mkdir -p "$d"
[ -f "$d/image.asm" ] || python3 -I tools/mkimage.py "build/$img.bin" > "$d/image.asm"
python3 -I tools/match.py --ref "build/$ref.bin" --symbols "src/$ref/symbols.txt" \
        --port "build/$img.bin" > "$d/symbols.txt" 2>/dev/null
# The five host-interrupt raisers are nine bytes apart and only the first is
# a call target, so the structural matcher cannot tell them apart.  Read them
# out of the bytes instead, before the notes are keyed to the names.
python3 -I tools/hostint.py --images "$img" --fix >/dev/null

# Same reason, for the interrupt handlers: the vector slot is exact where a
# structural match is not.
python3 -I tools/vecnames.py --images "$img" --fix >/dev/null

# Slot-derived names: a routine reached only through a jump table has no
# caller to reason from, but its slot says exactly which one it is.  Keyed by
# address rather than fingerprint, because two routines can be structurally
# identical and differ only in which slot holds them.
python3 -I tools/cmdmap.py --images "$img" --fix >/dev/null
python3 -I tools/seqmap.py --images "$img" --fix >/dev/null
python3 -I tools/tabmap.py --images "$img" --fix >/dev/null

# Data labels the emitter placed but could not name, matched on contents.
python3 -I tools/datmap.py --images "$img" --fix >/dev/null

# Hand-written names for this image alone, applied last so they win: for
# labels that are not routine entries, which the fingerprint table cannot
# carry, and for anything the matcher gets wrong.
if [ -f "$d/extra.txt" ]; then
        cat "$d/extra.txt" >> "$d/symbols.txt"
fi

# Both deadcode.txt files are named: the reference's so its dead-block
# commentary can be re-keyed by name like everything else, and this image's
# so those names exist to re-key onto.  Dead blocks live in deadcode.txt
# rather than symbols.txt, so without them no note can reach one.
python3 -I tools/portnotes.py --from-symbols "src/$ref/symbols.txt" \
        --to-symbols "$d/symbols.txt" --notes "src/$ref/notes.txt" \
        --image "build/$img.bin" --shared src/shared_notes.txt \
        --from-dead "src/$ref/deadcode.txt" --dead "$d/deadcode.txt" \
        > "$d/notes.txt" 2>/dev/null
# Dead blocks are listed so the emitter disassembles them instead of
# dumping opaque bytes; see src/<img>/deadcode.txt.
dead=""
[ -f "$d/deadcode.txt" ] && dead="--dead $d/deadcode.txt"
python3 -I tools/emit.py "build/$img.bin" --symbols "$d/symbols.txt" \
        --notes "$d/notes.txt" -o "$d/main.asm" --ram "$d/ram.inc" $dead >/dev/null
for r in "1000 4FFF" "FE00 FFFF"; do
  set -- $r
  python3 -I tools/build.py "$d/image.asm" --against "build/$img.bin" --from $1 --to $2 \
    2>&1 | tail -1 | sed "s/^/  $img  /"
done
