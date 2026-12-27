#!/bin/bash
# Originals (TGA/FBX) -> web copies. Usage: convert_chars.sh <originals dir>
D="$1"; O=public/assets/chars; mkdir -p $O
for d in "$D"/Military_*; do n=$(basename "$d"); [ -f "$d/$n.fbx" ] && cp "$d/$n.fbx" $O/
 for f in "$d"/*_color*.tga "$d"/*_normal.tga; do [ -f "$f" ] || continue; python3 -Ic "import sys,os;d=open(sys.argv[1],'rb').read(18);sys.exit(os.path.getsize(sys.argv[1])<18+d[0]+(d[12]|d[13]<<8)*(d[14]|d[15]<<8)*d[16]//8)" "$f" || { echo "incomplete: $f" >&2; continue; }; b=$(basename "$f" .tga); p=$(echo $b | sed -E 's/^s[mf][0-9]+_([a-z]+)_(color|normal).*/\1_\2/')
  [ -f "$O/${n}_$p.webp" ] && [ "$O/${n}_$p.webp" -nt "$f" ] && continue
  echo "$f|$O/${n}_$p.webp"; done; done | tr '\n' '\0' | xargs -0 -n1 -P 6 sh -c 'i="${0%%|*}"; o="${0##*|}"; t=$(mktemp -t tex).png; ffmpeg -v error -y -i "$i" -vf "scale=min(1024\,iw):-1:flags=lanczos,format=rgb24" "$t" </dev/null; cwebp -quiet -q 88 "$t" -o "$o"; rm -f "$t" "${t%.png}"'
