#!/usr/bin/env bash
# Tests for the editorconfig reader and the audit entrypoint.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=../lib/editorconfig.sh
. "$ROOT_DIR/lib/editorconfig.sh"

PASS=0
FAIL=0
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

check() {
  local label="$1"
  local expected="$2"
  local actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS + 1))
    printf 'ok   %s\n' "$label"
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$label" "$expected" "$actual"
  fi
}

match_result() {
  local path="$1"
  local pattern="$2"
  if ec_match "$path" "$pattern"; then
    printf 'match'
  else
    printf 'no-match'
  fi
}

check "shell glob matches nested path" "match" "$(match_result 'bin/ec-audit.sh' '*.sh')"
check "shell glob rejects python file" "no-match" "$(match_result 'tool.py' '*.sh')"
check "double star matches nested path" "match" "$(match_result 'tests/unit/run.sh' '**/*.sh')"
check "single star keeps one level" "no-match" "$(match_result 'tests/unit/run.sh' 'tests/*.sh')"

cat > "$WORK/sample.editorconfig" <<'CFG'
root = true

[*]
indent_style = space
indent_size = 2

[*.go]
indent_style = tab
CFG

lookup_value() {
  local path="$1"
  local key="$2"
  ec_lookup "$WORK/sample.editorconfig" "$path" | sed -n "s/^${key}=//p" | tail -n 1
}

check "python file keeps baseline indent" "space" "$(lookup_value 'app.py' 'indent_style')"
check "go file overrides indent style" "tab" "$(lookup_value 'cmd/main.go' 'indent_style')"
check "baseline indent size survives override" "2" "$(lookup_value 'cmd/main.go' 'indent_size')"

mkdir -p "$WORK/repo"
cat > "$WORK/repo/.editorconfig" <<'CFG'
[*]
trim_trailing_whitespace = true
insert_final_newline = true
indent_style = space
CFG
printf 'clean line\n' > "$WORK/repo/clean.sh"

status=0
if "$ROOT_DIR/bin/ec-audit.sh" --root "$WORK/repo" --quiet >/dev/null 2>&1; then
  status=0
else
  status=$?
fi
check "clean tree passes the audit" "0" "$status"

printf 'dirty line   \n' > "$WORK/repo/dirty.sh"
status=0
if "$ROOT_DIR/bin/ec-audit.sh" --root "$WORK/repo" --quiet >/dev/null 2>&1; then
  status=0
else
  status=$?
fi
check "trailing whitespace fails the audit" "1" "$status"

status=0
if "$ROOT_DIR/bin/ec-audit.sh" --root "$WORK/missing" --quiet >/dev/null 2>&1; then
  status=0
else
  status=$?
fi
check "missing root exits with usage error" "2" "$status"

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
exit 0
