#!/usr/bin/env bash
# Existing pinned free exposure checker; mutually exclusive automatic/manual calls.
set -euo pipefail
D=~/openai-local
mkdir -p "$D/bin" "$D/x"
cd "$D"
marker=sea-ledger-exposure-b13642.sha256
if [ -x bin/llama-mtmd-cli ] && [ -s model.gguf ] && [ -s mmproj.gguf ] &&
   [ -s "$marker" ] && sha256sum -c "$marker" >/dev/null 2>&1; then
  echo 'Existing exact exposure runtime/model bytes reused (local checksum record)'
  exit 0
fi
B=https://github.com/ggml-org/llama.cpp/releases/download/b13642
curl -fsSL --retry 3 -o l.zip "$B/llama-b13642-bin-ubuntu-x64.zip" && unzip -q -o l.zip -d x || { curl -fsSL --retry 3 -o l.tgz "$B/llama-b13642-bin-ubuntu-x64.tar.gz"; tar -xzf l.tgz -C x; }
cp -r "$(dirname "$(find x -name llama-mtmd-cli -type f | head -1)")"/* bin/
H=https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/main
curl -fsSL --retry 3 -o model.gguf.part "$H/gemma-3-4b-it-Q4_K_M.gguf"
curl -fsSL --retry 3 -o mmproj.gguf.part "$H/mmproj-model-f16.gguf"
mv model.gguf.part model.gguf
mv mmproj.gguf.part mmproj.gguf
[ -x bin/llama-mtmd-cli ] && [ -s model.gguf ] && [ -s mmproj.gguf ]
find bin -type f -print0 | sort -z | xargs -0 sha256sum > "$marker.tmp"
sha256sum model.gguf mmproj.gguf >> "$marker.tmp"
mv "$marker.tmp" "$marker"
ls -la bin/llama-mtmd-cli model.gguf mmproj.gguf
