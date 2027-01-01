#!/bin/sh
# Opens every layer of an image and searches it for a text.
# Use: sh peek.sh IMAGE TEXT
image=$1
text=$2
dir=$(mktemp -d)
docker save "$image" | tar -xf - -C "$dir"
found=no
for blob in "$dir"/blobs/sha256/*; do
  if tar -tf "$blob" >/dev/null 2>&1; then
    mkdir "$dir/layer"
    tar -xf "$blob" -C "$dir/layer" 2>/dev/null
    hits=$(cd "$dir/layer" && grep -rI "$text" . 2>/dev/null | sed 's/^\.//')
    chmod -R u+w "$dir/layer"
    rm -r "$dir/layer"
    if [ -n "$hits" ]; then
      echo "found in a layer: $hits"
      found=yes
    fi
  elif grep -q "$text" "$blob"; then
    echo "found in the image settings"
    found=yes
  fi
done
[ "$found" = no ] && echo "not found in any layer"
rm -r "$dir"
