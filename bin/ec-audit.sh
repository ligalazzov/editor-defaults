#!/usr/bin/env bash
# Audit text files against the whitespace rules declared in .editorconfig.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/editorconfig.sh
. "$SCRIPT_DIR/../lib/editorconfig.sh"

TAB_PREFIX="$(printf '\t')"
VIOLATIONS=0

usage() {
  cat <<'USAGE'
usage: ec-audit.sh [options]

  --root DIR      directory to scan (default: .)
  --config FILE   editorconfig file (default: <root>/.editorconfig)
  --quiet         print the summary only
  -h, --help      show this message

exit codes: 0 clean, 1 violations found, 2 bad usage
USAGE
}

report() {
  local quiet="$1"
  local rel="$2"
  local message="$3"
  if [ "$quiet" -eq 0 ]; then
    printf '%s: %s\n' "$rel" "$message"
  fi
}

check_file() {
  local config="$1"
  local root="$2"
  local quiet="$3"
  local path="$4"
  local rel=""
  local settings=""
  local key=""
  local value=""
  local style=""
  local trim_ws=""
  local final_nl=""

  rel="${path#"$root"/}"
  settings="$(ec_lookup "$config" "$rel")"
  if [ -z "$settings" ]; then
    return 0
  fi

  while IFS='=' read -r key value; do
    case "$key" in
      indent_style) style="$value" ;;
      trim_trailing_whitespace) trim_ws="$value" ;;
      insert_final_newline) final_nl="$value" ;;
    esac
  done <<< "$settings"

  if [ "$trim_ws" = "true" ] && grep -q '[[:blank:]]$' "$path"; then
    report "$quiet" "$rel" "trailing whitespace"
    VIOLATIONS=$((VIOLATIONS + 1))
  fi

  if [ "$final_nl" = "true" ] && [ -n "$(tail -c 1 "$path")" ]; then
    report "$quiet" "$rel" "missing final newline"
    VIOLATIONS=$((VIOLATIONS + 1))
  fi

  if [ "$style" = "space" ] && grep -q "^${TAB_PREFIX}" "$path"; then
    report "$quiet" "$rel" "tab indent where spaces are configured"
    VIOLATIONS=$((VIOLATIONS + 1))
  fi

  if [ "$style" = "tab" ] && grep -q '^ ' "$path"; then
    report "$quiet" "$rel" "space indent where tabs are configured"
    VIOLATIONS=$((VIOLATIONS + 1))
  fi
}

main() {
  local root="."
  local config=""
  local quiet=0
  local path=""
  local scanned=0

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --root)
        root="${2:-}"
        shift 2 || return 2
        ;;
      --config)
        config="${2:-}"
        shift 2 || return 2
        ;;
      --quiet)
        quiet=1
        shift
        ;;
      -h|--help)
        usage
        return 0
        ;;
      *)
        printf 'unknown option: %s\n' "$1" >&2
        usage >&2
        return 2
        ;;
    esac
  done

  if [ -z "$root" ] || [ ! -d "$root" ]; then
    printf 'root directory not found: %s\n' "$root" >&2
    return 2
  fi
  root="${root%/}"
  if [ -z "$root" ]; then
    root="/"
  fi
  if [ -z "$config" ]; then
    config="$root/.editorconfig"
  fi
  if [ ! -f "$config" ]; then
    printf 'editorconfig not found: %s\n' "$config" >&2
    return 2
  fi

  while IFS= read -r path; do
    check_file "$config" "$root" "$quiet" "$path"
    scanned=$((scanned + 1))
  done < <(find "$root" -type d -name .git -prune -o -type f \( -name '*.sh' -o -name '*.bash' -o -name '*.py' -o -name '*.go' -o -name '*.md' -o -name '*.json' -o -name '*.yml' -o -name '*.yaml' -o -name '*.toml' -o -name '.editorconfig' \) -print)

  printf 'scanned %d file(s), %d violation(s)\n' "$scanned" "$VIOLATIONS"
  if [ "$VIOLATIONS" -gt 0 ]; then
    return 1
  fi
  return 0
}

main "$@"
