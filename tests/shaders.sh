#!/usr/bin/env bash
# Compile and run every shader in the real mpv, on the CPU: needs mpv, Xvfb and the
# lavapipe Vulkan driver (Arch: mpv xorg-server-xvfb vulkan-swrast).
# Each one plays one second of a test pattern. A 640x360 source is scaled up to
# 960x540 and a 1920x1080 one down to it, so that every !WHEN condition is met once.
set -euo pipefail

if [[ -z "${SHADER_TEST_DISPLAY:-}" ]]; then
  SHADER_TEST_DISPLAY=1 exec xvfb-run -a -s "-screen 0 960x540x24" "$0"
fi
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf -- "$out"' EXIT

run() { # run NAME WxH CHROMA SHADER...
  local name="$1" size="$2" pix="$3" log="$out/$1.log" shader opts=()
  shift 3
  for shader in "$@"; do opts+=(--glsl-shader="shaders/$shader.glsl"); done
  mpv --no-config --msg-level=all=v --log-file="$log" \
    --vo=gpu-next --gpu-api=vulkan --gpu-context=x11vk --gpu-sw=yes --no-border --geometry=960x540+0+0 --autofit=960x540 --ao=null \
    --frames=5 "${opts[@]}" "av://lavfi:testsrc2=size=$size:rate=25,format=$pix" >/dev/null 2>&1 \
    || { echo "FAIL $name: mpv exited $?"; tail -8 "$log"; return 1; }
  if grep -v 'success' "$log" | grep -iE 'shader.*(error|fail)|failed (parsing|compil)|disabling hook'; then
    echo "FAIL $name"; return 1
  fi
  # A pass whose !WHEN never matched compiles nothing, so look for each by name.
  if [[ "$name" != chain ]]; then
    while IFS= read -r desc; do
      grep -qF -- "$desc" "$log" || { echo "FAIL $name: did not run: $desc"; return 1; }
    done < <(sed -n 's|^//!DESC ||p' "shaders/$name.glsl")
  fi
  echo "ok   $name"
}

pids=()
for shader in luma_fit_pre deblock_dehalo luma_fit scene_grade filmic_grade panel_gamut; do
  run "$shader" 1920x1080 yuv420p "$shader" & pids+=($!)
done
for shader in chroma_resite chroma_pop; do
  run "$shader" 640x360 yuv444p "$shader" & pids+=($!)
done
run chain 1920x1080 yuv420p luma_fit_pre deblock_dehalo luma_fit chroma_resite chroma_pop scene_grade & pids+=($!)

failed=0
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
exit "$failed"
