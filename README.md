# editor-defaults

Editor settings for indentation and whitespace, kept in one `.editorconfig`, plus a
small shell audit that fails when a file drifts from those rules. Any editor with
EditorConfig support picks the file up; the audit needs nothing beyond bash.

## What it covers

- `indent_style` and `indent_size` per language: two spaces for shell, JSON, YAML
  and TOML, four for Python, tabs for Go and Makefiles.
- `trim_trailing_whitespace = true` everywhere except Markdown, where two trailing
  spaces are a hard line break.
- `insert_final_newline = true` for every tracked text file.
- `charset = utf-8` and `end_of_line = lf`, with no per-file exceptions.
- Language sections override the `[*]` baseline. The audit applies the last
  matching section, which is how editors resolve overrides in practice.

## Usage

```
./bin/ec-audit.sh --root .
./bin/ec-audit.sh --root . --quiet
```

Output for a tree with two problems:

```
docs/notes.md: trailing whitespace
bin/ec-audit.sh: missing final newline
scanned 12 file(s), 2 violation(s)
```

Exit codes: `0` clean, `1` violations found, `2` bad arguments or missing config.

## Caveats

- The reader understands `*`, `**`, `?` and literal paths. Brace expansion such as
  `[*.{json,yml}]` is not supported, so write one section per extension.
- Only indentation and whitespace keys are checked. `charset` and `end_of_line`
  are there for editors and are not audited.
- Files with no matching section are skipped instead of guessed at.

## Tests

```
./tests/run_tests.sh
```
