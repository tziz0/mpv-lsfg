#!/usr/bin/env bash
# Copy the launcher and shaders into your home directory. Needs no root. Your
# mpv.conf and lsfg-vk settings are not touched: see config/ for what to add.
# --as-mpv also installs bin/mpv, which shadows /usr/bin/mpv in ~/.local/bin.
set -euo pipefail

src=$(dirname "$(readlink -f "$0")")
config="${XDG_CONFIG_HOME:-$HOME/.config}"

programs=(mpv-lsfg lsfg-dll-check)
case "${1:-}" in
  "") ;;
  --as-mpv) programs+=(mpv) ;;
  *) echo "usage: ./install.sh [--as-mpv]" >&2; exit 2 ;;
esac

for name in "${programs[@]}"; do
  target="$HOME/.local/bin/$name"
  if [[ -e $target ]] && ! cmp -s "$src/bin/$name" "$target"; then
    cp -a "$target" "$target.bak"
    echo "kept your old $target as $name.bak"
  fi
  install -Dm755 "$src/bin/$name" "$target"
done
install -Dm755 -t "$HOME/.local/libexec" "$src/libexec/mpv-lsfg-ytdl-shim"
install -Dm644 -t "$config/mpv/scripts" "$src/scripts/lsfg_guard.lua"
install -Dm644 -t "$config/mpv/shaders" "$src"/shaders/*
[[ -e $config/mpv-lsfg/config.env ]] || install -Dm644 -t "$config/mpv-lsfg" "$src/config/config.env"

echo "Installed. Try: mpv-lsfg --lsfg-dry-run some-video.mkv"
