#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/vectolith-labs/blud.cpp.git"
REPO_DIR="${BLUD_SOURCE_DIR:-__blud_cpp__}"
BUILD_DIR="${BLUD_BUILD_DIR:-$REPO_DIR/build}"
MODEL="${BLUD_MODEL:-}"
PROMPT="${BLUD_PROMPT:-}"
CLEAN=0

usage() {
  cat <<'EOF'
Usage: ./server-llm.sh [--model FILE] [--prompt TEXT] [--source DIR] [--build DIR] [--clean]

Builds and runs the Vectolith Labs BLUD native inference executable.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --model) MODEL="$2"; shift 2 ;;
    --prompt) PROMPT="$2"; shift 2 ;;
    --source) REPO_DIR="$2"; shift 2 ;;
    --build) BUILD_DIR="$2"; shift 2 ;;
    --clean) CLEAN=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) printf '[E] Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

for cmd in git cmake; do
  command -v "$cmd" >/dev/null 2>&1 || { printf '[E] Required command not found: %s\n' "$cmd" >&2; exit 1; }
done

if [[ ! -d "$REPO_DIR/.git" ]]; then
  printf '[I] Cloning %s\n' "$REPO_URL"
  git clone --branch main "$REPO_URL" "$REPO_DIR"
else
  printf '[I] Updating %s\n' "$REPO_DIR"
  git -C "$REPO_DIR" fetch origin main
  git -C "$REPO_DIR" checkout main
  git -C "$REPO_DIR" pull --ff-only origin main
fi

if [[ "$CLEAN" -eq 1 ]]; then
  rm -rf "$BUILD_DIR"
fi

printf '[I] Configuring BLUD in %s\n' "$BUILD_DIR"
cmake -S "$REPO_DIR" -B "$BUILD_DIR" -DBLUD_BUILD_EXAMPLES=ON -DBLUD_BUILD_TESTS=OFF
printf '[I] Building Vectolith Labs blud_infer\n'
cmake --build "$BUILD_DIR" --config Release --parallel

EXECUTABLE="$BUILD_DIR/examples/blud_infer"
if [[ ! -x "$EXECUTABLE" ]]; then
  printf '[E] Expected executable not found: %s\n' "$EXECUTABLE" >&2
  exit 1
fi

if [[ -z "$MODEL" ]]; then
  printf '[I] Build complete: %s\n' "$EXECUTABLE"
  printf '[I] Run with --model MODEL.gguf --prompt "your prompt"\n'
  exit 0
fi
if [[ -z "$PROMPT" ]]; then
  printf '[E] --prompt is required when --model is supplied\n' >&2
  exit 2
fi

printf '[I] Running Vectolith Labs BLUD\n'
exec "$EXECUTABLE" "$MODEL" "$PROMPT"
