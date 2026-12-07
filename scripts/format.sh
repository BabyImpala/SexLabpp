#!/usr/bin/env bash
# Applies clang-format (using the repo's .clang-format) to all C++ sources under src/.
#
# Usage:  scripts/format.sh [--check]
#   --check   change nothing; list files that need formatting and exit 1 if any do
#             (handy for CI / pre-commit)
# Set CLANG_FORMAT to use a specific binary, e.g. CLANG_FORMAT=clang-format-18.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

cf="${CLANG_FORMAT:-clang-format}"
command -v "$cf" >/dev/null 2>&1 || { echo "$cf not found (set CLANG_FORMAT or install clang-format)" >&2; exit 1; }

case "${1:-}" in
  "")        args=(-i) ;;
  --check)   args=(--dry-run -Werror) ;;
  -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
  *) echo "Unknown option: $1" >&2; exit 1 ;;
esac

find src -type f \( -name '*.cpp' -o -name '*.h' \) -print0 \
  | xargs -0 "$cf" --style=file "${args[@]}"
echo "clang-format ${1:-applied} on src/"
