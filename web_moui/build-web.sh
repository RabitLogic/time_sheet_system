#!/usr/bin/env bash
# 构建并起本地静态服务，供 web_moui/web_wasm 原型使用。
# 用法：bash web_moui/build-web.sh  [端口，默认 8080]
set -euo pipefail
cd "$(dirname "$0")/.."

PORT="${1:-8080}"

echo "=== [1/2] 构建 web_wasm（wasm-gc）==="
moon build web_moui/web_wasm --target wasm-gc

echo "=== [2/2] 从仓库根目录起静态服务 :$PORT ==="
echo "打开 http://127.0.0.1:$PORT/web_moui/web_wasm/index.html（需要 WebGPU 浏览器）"
python3 -m http.server "$PORT" --bind 127.0.0.1
