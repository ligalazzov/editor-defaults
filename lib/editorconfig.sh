# shellcheck shell=bash
# Reader for the indentation and whitespace keys in .editorconfig.

ec_trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

ec_glob_to_regex() {
  local pattern="$1"
  local prefix=""
  local out=""
  local i=0
  local char=""
  local next=""
  case "$pattern" in
    */*) ;;
    *) prefix='(.*/)?' ;;
  esac
  while [ "$i" -lt "${#pattern}" ]; do
    char="${pattern:i:1}"
    next=""
    if [ "$((i + 1))" -lt "${#pattern}" ]; then
      next="${pattern:i+1:1}"
    fi
    case "$char" in
      '*')
        if [ "$next" = "*" ]; then
          out+='.*'
          i=$((i + 2))
          continue
        fi
        out+='[^/]*'
        ;;
      '?')
        out+='[^/]'
        ;;
      '.')
        out+='\.'
        ;;
      *)
        out+="$char"
        ;;
    esac
    i=$((i + 1))
  done
  printf '^%s%s$' "$prefix" "$out"
}

ec_match() {
  local path="$1"
  local pattern="$2"
  local regex=""
  regex="$(ec_glob_to_regex "$pattern")"
  [[ "$path" =~ $regex ]]
}

ec_lookup() {
  local file="$1"
  local path="$2"
  local line=""
  local key=""
  local value=""
  local section=""
  local active=0
  [ -f "$file" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(ec_trim "$line")"
    if [ -z "$line" ]; then
      continue
    fi
    case "$line" in
      \[*\])
        section="${line#\[}"
        section="${section%\]}"
        if [ "$section" = "*" ] || ec_match "$path" "$section"; then
          active=1
        else
          active=0
        fi
        ;;
      *=*)
        if [ "$active" -ne 1 ]; then
          continue
        fi
        key="$(ec_trim "${line%%=*}")"
        value="$(ec_trim "${line#*=}")"
        printf '%s=%s\n' "$key" "$value"
        ;;
    esac
  done < "$file"
}
