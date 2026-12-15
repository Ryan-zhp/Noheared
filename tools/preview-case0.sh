#!/usr/bin/env bash
# 只运行教学样片，隔离正式版的用户目录。
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
export XDG_DATA_HOME="${XDG_CACHE_HOME:-$HOME/.cache}/earwitness-preview"
godot=${GODOT:-"$HOME/.local/share/godot/Godot_v4.7.2-stable_linux.x86_64"}
exec "$godot" --path "$root/game" res://ui/darkroom/case0.tscn "$@"
