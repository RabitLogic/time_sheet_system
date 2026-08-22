#!/usr/bin/env bash
# 构建 MOUI 原型为 Android APK（Capacitor WebView 承载）。
# 依赖：MoonBit、Node、JDK21、Android SDK（默认 /home/rabitlogic/android-env）。
# 用法：bash web_moui/build-apk.sh
set -euo pipefail
cd "$(dirname "$0")/.."

JAVA_HOME="${JAVA_HOME:-/home/rabitlogic/android-env/jdk21}"
ANDROID_HOME="${ANDROID_HOME:-/home/rabitlogic/android-env/android-sdk}"
ESBUILD="${ESBUILD:-web/node_modules/.bin/esbuild}"

echo "=== [1/4] 构建 MOUI wasm-gc ==="
moon build web_moui/web_wasm --target wasm-gc

echo "=== [2/4] 组装自包含 dist ==="
rm -rf web_moui/apk/dist
mkdir -p web_moui/apk/dist
"$ESBUILD" \
  .mooncakes/wzzc-dev/moui_web_renderer/runtime.js \
  --bundle --format=esm \
  --outfile=web_moui/apk/dist/runtime.js
cp _build/wasm-gc/debug/build/web_moui/web_wasm/web_wasm.wasm web_moui/apk/dist/web_wasm.wasm
cp web_moui/web_wasm/index.html web_moui/apk/dist/index.html
# 改写资源路径，指向本地 dist
sed -i 's#../../.mooncakes/wzzc-dev/moui_web_renderer/runtime.js#./runtime.js#' web_moui/apk/dist/index.html
sed -i 's#../../_build/wasm-gc/debug/build/web_moui/web_wasm/web_wasm.wasm#./web_wasm.wasm#' web_moui/apk/dist/index.html

echo "=== [3/4] Capacitor sync ==="
(cd web_moui/apk && npx cap sync android)

echo "=== [4/4] Gradle assembleRelease ==="
export JAVA_HOME ANDROID_HOME
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
(cd web_moui/apk/android && ./gradlew assembleRelease)

echo "完成：web_moui/apk/android/app/build/outputs/apk/release/app-release.apk"
