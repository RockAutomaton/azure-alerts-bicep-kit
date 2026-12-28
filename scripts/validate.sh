#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

FIX_FORMAT=false
if [[ "${1:-}" == "--fix" ]]; then
  FIX_FORMAT=true
fi

bicep_version_key() {
  local bin="$1"
  "$bin" --version 2>&1 | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 | awk -F. '{ printf "%05d%05d%05d\n", $1, $2, $3 }'
}

if [[ -n "${BICEP_BIN:-}" ]]; then
  BICEP=("$BICEP_BIN")
else
  best_bin=""
  best_ver=""
  for candidate in "$(command -v bicep 2>/dev/null || true)" "${HOME}/.azure/bin/bicep"; do
    if [[ -n "$candidate" && -x "$candidate" ]]; then
      ver="$(bicep_version_key "$candidate" || true)"
      if [[ -z "$best_bin" || "$ver" > "$best_ver" ]]; then
        best_bin="$candidate"
        best_ver="$ver"
      fi
    fi
  done

  if [[ -n "$best_bin" ]]; then
    BICEP=("$best_bin")
  elif command -v az >/dev/null 2>&1; then
    BICEP=(az bicep)
  else
    echo "Error: neither 'bicep' nor 'az' CLI was found in PATH." >&2
    exit 1
  fi
fi

echo "Using Bicep: $("${BICEP[@]}" --version 2>/dev/null || "${BICEP[@]}" version 2>/dev/null)"

check_bicep_file() {
  local file="$1"
  local output

  if [[ "$FIX_FORMAT" == true ]]; then
    echo "--> formatting $file"
    "${BICEP[@]}" format "$file" >/dev/null
  else
    echo "--> checking format $file"
    if ! diff -u "$file" <("${BICEP[@]}" format "$file" --stdout) >/dev/null; then
      echo "Error: $file is not canonically formatted. Run './scripts/validate.sh --fix' or 'bicep format $file'." >&2
      exit 1
    fi
  fi

  echo "--> linting $file"
  if ! output="$("${BICEP[@]}" lint "$file" 2>&1)"; then
    echo "$output" >&2
    exit 1
  fi
  if [[ -n "$output" ]]; then
    echo "$output" >&2
    echo "Error: lint warnings/messages found in $file" >&2
    exit 1
  fi

  echo "--> building $file"
  if ! output="$("${BICEP[@]}" build "$file" --stdout 2>&1 >/dev/null)"; then
    echo "$output" >&2
    exit 1
  fi
  if [[ -n "$output" ]]; then
    echo "$output" >&2
    echo "Error: build warnings/messages found in $file" >&2
    exit 1
  fi
}

check_bicepparam_file() {
  local file="$1"
  local output

  echo "--> building params $file"
  if ! output="$("${BICEP[@]}" build-params "$file" --stdout 2>&1 >/dev/null)"; then
    echo "$output" >&2
    exit 1
  fi
  if [[ -n "$output" ]]; then
    echo "$output" >&2
    echo "Error: build-params warnings/messages found in $file" >&2
    exit 1
  fi
}

check_bicep_file "main.bicep"

for f in types/*.bicep modules/*.bicep; do
  check_bicep_file "$f"
done

for f in examples/*.bicepparam; do
  check_bicepparam_file "$f"
done

if [[ -d tests ]] && command -v python3 >/dev/null 2>&1; then
  echo "--> running contract tests"
  python3 -m unittest discover -s tests -v
fi

echo "All Bicep templates, modules, types, parameter files, and contract tests passed with zero warnings."
