#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

FIX_FORMAT=false
if [[ "${1:-}" == "--fix" ]]; then
  FIX_FORMAT=true
fi

if command -v bicep >/dev/null 2>&1; then
  BICEP=(bicep)
elif command -v az >/dev/null 2>&1; then
  BICEP=(az bicep)
else
  echo "Error: neither 'bicep' nor 'az' CLI was found in PATH." >&2
  exit 1
fi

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
