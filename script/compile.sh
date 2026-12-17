#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${ROOT}/build"
mkdir -p "${OUT}"

if ! command -v solc >/dev/null 2>&1; then
  printf 'solc not found on PATH\n' >&2
  exit 127
fi

solc --version
solc --bin --abi --optimize \
  --overwrite \
  -o "${OUT}" \
  "${ROOT}/src/SameBlockFlashGuard.sol"

printf 'artifacts written to %s\n' "${OUT}"
