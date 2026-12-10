#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/vectolith-labs/blud.cpp.git"
REPO_DIR="${BLUD_SOURCE_DIR:-$HOME/.cache/vectolith-labs/blud.cpp}"
BUILD_DIR="${BLUD_BUILD_DIR:-$REPO_DIR/build-cpu}"
MODEL="${BLUD_MODEL:-}"
PROMPT="${BLUD_PROMPT:-}"

usage() {
  cat <<'EOF'
Usage: ./dgx-spark.sh [--model FILE] [--prompt TEXT] [--source DIR] [--build DIR]

Builds the Vectolith Labs BLUD native runtime on a DGX Spark host and optionally
runs blud_infer. The script does not install or launch another organization's
runtime.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --model) MODEL="$2"; shift 2 ;;
    --prompt) PROMPT="$2"; shift 2 ;;
    --source) REPO_DIR="$2"; shift 2 ;;
    --build) BUILD_DIR="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) printf '[E] Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

for cmd in git cmake; do
  command -v "$cmd" >/dev/null 2>&1 || { printf '[E] Required command not found: %s\n' "$cmd" >&2; exit 1; }
done

printf '[I] Preparing Vectolith Labs BLUD for DGX Spark\n'
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia-smi --query-gpu=name --format=csv,noheader || printf '[W] NVIDIA diagnostics unavailable\n'
fi

mkdir -p "$(dirname "$REPO_DIR")"
if [[ ! -d "$REPO_DIR/.git" ]]; then
  git clone --branch main "$REPO_URL" "$REPO_DIR"
else
  git -C "$REPO_DIR" fetch origin main
  git -C "$REPO_DIR" checkout main
  git -C "$REPO_DIR" pull --ff-only origin main
fi

cmake -S "$REPO_DIR" -B "$BUILD_DIR" -DBLUD_BUILD_EXAMPLES=ON -DBLUD_BUILD_TESTS=OFF
cmake --build "$BUILD_DIR" --config Release --parallel
EXECUTABLE="$BUILD_DIR/examples/blud_infer"
if [[ ! -x "$EXECUTABLE" ]]; then
  printf '[E] Expected executable not found: %s\n' "$EXECUTABLE" >&2
  exit 1
fi

if [[ -z "$MODEL" ]]; then
  printf '[I] Vectolith Labs BLUD build complete: %s\n' "$EXECUTABLE"
  printf '[I] Run with --model MODEL.gguf --prompt "your prompt"\n'
  exit 0
fi
if [[ -z "$PROMPT" ]]; then
  printf '[E] --prompt is required when --model is supplied\n' >&2
  exit 2
fi
exec "$EXECUTABLE" "$MODEL" "$PROMPT"
