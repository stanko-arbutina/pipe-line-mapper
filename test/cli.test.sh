#!/usr/bin/env bash
set -euo pipefail

# ── Test runner for pipe-line-mapper ────────────────────────────────────────
# Usage: npm test                        (builds + runs all tests)
#        npm run test:shell              (runs tests without rebuilding)
#        bash test/cli.test.sh           (runs directly)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CLI="$PROJECT_DIR/dist/cli.js"
PASS=0
FAIL=0

# ── Colors ─────────────────────────────────────────────────────────────────

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m' # No Color

# ── Helpers ────────────────────────────────────────────────────────────────

assert_eq() {
  local label="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    echo -e "  ${GREEN}PASS${NC} $label"
    PASS=$((PASS + 1))
  else
    echo -e "  ${RED}FAIL${NC} $label"
    echo "    expected: '$expected'"
    echo "    actual:   '$actual'"
    FAIL=$((FAIL + 1))
  fi
}

assert_contains() {
  local label="$1" needle="$2" haystack="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    echo -e "  ${GREEN}PASS${NC} $label"
    PASS=$((PASS + 1))
  else
    echo -e "  ${RED}FAIL${NC} $label"
    echo "    expected to contain: '$needle'"
    echo "    actual:              '$haystack'"
    FAIL=$((FAIL + 1))
  fi
}

# Run a command (no piped stdin), capture combined stdout+stderr and exit code.
# Usage: run_cmd "output_var" "code_var" -- arg1 arg2 ...
run_cmd() {
  local _outvar="$1" _codevar="$2"; shift 2
  local _output _code
  set +e
  _output="$("$@" 2>&1 </dev/null)"
  _code=$?
  set -e
  printf -v "$_outvar" '%s' "$_output"
  printf -v "$_codevar" '%s' "$_code"
}

# Assert an error: exit 1, exactly the given output, no stack trace.
# Usage: assert_error "label" "expected line" "$out" "$code"
assert_error() {
  local label="$1" expected="$2" out="$3" code="$4"
  if [ "$code" = "1" ] && [ "$out" = "$expected" ]; then
    echo -e "  ${GREEN}PASS${NC} $label"
    PASS=$((PASS + 1))
  else
    echo -e "  ${RED}FAIL${NC} $label"
    echo "    expected (exit 1): '$expected'"
    echo "    actual   (exit $code): '$out'"
    FAIL=$((FAIL + 1))
  fi
}

# Like run_cmd, but feeds the given text on stdin.
# Usage: run_pipe "output_var" "code_var" "input" -- arg1 arg2 ...
run_pipe() {
  local _outvar="$1" _codevar="$2" _input="$3"; shift 3
  local _output _code
  set +e
  _output="$(printf '%s' "$_input" | "$@" 2>&1)"
  _code=$?
  set -e
  printf -v "$_outvar" '%s' "$_output"
  printf -v "$_codevar" '%s' "$_code"
}

# ── Isolated home ──────────────────────────────────────────────────────────
# The registry lives in $HOME/.pipe-line-mapper, so point HOME at a temp dir
# to keep the real registry untouched. Removed on exit, pass or fail.

TEST_HOME="$(mktemp -d)"
trap 'rm -rf "$TEST_HOME"' EXIT
export HOME="$TEST_HOME"

# ── Tests ──────────────────────────────────────────────────────────────────

echo ""
echo "=== pipe-line-mapper shell tests ==="
echo ""

# ═══════════════════════════════════════════════════════════════════════════
# -f / -e transform tests
# ═══════════════════════════════════════════════════════════════════════════

echo "── -f / -e transforms ──"
echo ""

# 1: -f default export
assert_eq \
  "-f test/toUpperCaseDefault.js" \
  "HELLO" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/toUpperCaseDefault.js")"

# 2: -f named export
assert_eq \
  "-f test/toUpperCase.js (named export)" \
  "HELLO" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/toUpperCase.js")"

# 3: -f multiline
assert_eq \
  "-f test/toUpperCaseDefault.js (multiline)" \
  $'HELLO\nWORLD' \
  "$(printf "hello\nworld\n" | node "$CLI" -f "$PROJECT_DIR/test/toUpperCaseDefault.js")"

# 4: -f filter (returns undefined)
assert_eq \
  "-f test/uppercaseFilterSkip.js (filter 'skip')" \
  $'HELLO\nALOHA' \
  "$(printf "hello\nskip\nskip me\naloha\n" | node "$CLI" -f "$PROJECT_DIR/test/uppercaseFilterSkip.js")"

# 5: -f with index
assert_eq \
  "-f test/withIndex.js" \
  $'0:hello\n1:world' \
  "$(printf "hello\nworld\n" | node "$CLI" -f "$PROJECT_DIR/test/withIndex.js")"

# 6: -f with util._ (lodash)
assert_eq \
  "-f test/capitalize.js (lodash)" \
  "Hello" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/capitalize.js")"

# 7: -f with util.shellExec
assert_eq \
  "-f test/shellExec.js" \
  "hello" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/shellExec.js")"

# 8: -f with positional args ($1)
assert_eq \
  "-f test/withArgs.js (positional \$1)" \
  "PREFIX" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/withArgs.js" PREFIX)"

# 9: -f with --key=value args
assert_eq \
  "-f test/withKeyValue.js (--key=value)" \
  "truc" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/withKeyValue.js" --label=truc)"

# 10: -f with --flag args
assert_eq \
  "-f test/withFlag.js (--flag)" \
  "true" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/withFlag.js" --verbose)"

# 11: -f with -x short flag
assert_eq \
  "-f test/withShortFlag.js (-x short flag)" \
  "5" \
  "$(echo "hello" | node "$CLI" -f "$PROJECT_DIR/test/withShortFlag.js" -n 5)"

# 12: -e inline expression
assert_eq \
  "-e '(line) => line.toUpperCase()'" \
  "HELLO" \
  "$(echo "hello" | node "$CLI" -e '(line) => line.toUpperCase()')"

# 13: -e with index
assert_eq \
  "-e with index" \
  $'0:hello\n1:world' \
  "$(printf "hello\nworld\n" | node "$CLI" -e '(line, i) => `${i}:${line}`')"

# 14: -e with filter
assert_eq \
  "-e filter (skip lines with 'skip')" \
  $'HELLO\nALOHA' \
"$(printf 'hello\nskip me\naloha\n' | node "$CLI" -e $'(line) => line.includes("skip") ? undefined : line.toUpperCase()')"

# Async transforms: random delays, output still in input order
assert_eq \
  "-e async keeps input order" \
  $'a\nb\nc\nd\ne' \
  "$(printf 'a\nb\nc\nd\ne\n' | node "$CLI" -e '(line) => new Promise((r) => setTimeout(() => r(line), Math.random() * 30))')"

# EPIPE: the reader closes early; the CLI exits 0 with nothing on stderr
set +e
seq 1 200000 | node "$CLI" -e 'async (line) => line' 2>"$TEST_HOME/epipe.err" | head -n1 >/dev/null
epipe_code="${PIPESTATUS[1]}"
set -e
assert_eq "EPIPE (| head): exit code" "0" "$epipe_code"
assert_eq "EPIPE (| head): no stderr" "" "$(cat "$TEST_HOME/epipe.err")"

# Backpressure: a slow reader still gets every line
assert_eq \
  "slow reader gets every line" \
  "200000" \
  "$(seq 1 200000 | node "$CLI" -e '(line) => line + "-padding-padding-padding"' | (sleep 1; cat) | wc -l | tr -d ' ')"

# ═══════════════════════════════════════════════════════════════════════════
# Registry: save, list, run, view, desc, rm (chained, tmp-* prefixed)
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── Registry commands ──"
echo ""

# 15: --save with -f
run_cmd out code node "$CLI" -f "$PROJECT_DIR/test/toUpperCaseDefault.js" --save tmp-test-f
assert_eq \
  "--save with -f (exit code)" \
  "0" \
  "$code"
assert_contains \
  "--save with -f (stderr)" \
  "Saved as \"tmp-test-f\"" \
  "$out"

# 16: --save with -e
run_cmd out code node "$CLI" -e '(line) => line.toLowerCase()' --save tmp-test-e
assert_eq \
  "--save with -e (exit code)" \
  "0" \
  "$code"
assert_contains \
  "--save with -e (stderr)" \
  "Saved as \"tmp-test-e\"" \
  "$out"

# 17: --save with --desc
run_cmd out code node "$CLI" -e '(line) => line' --save tmp-test-desc --desc "just echoes"
assert_eq \
  "--save with --desc (exit code)" \
  "0" \
  "$code"

# 18: --save with --force (overwrite)
run_cmd out code node "$CLI" -e '(line) => line' --save tmp-test-force
run_cmd out code node "$CLI" -e '(line) => line.toUpperCase()' --save tmp-test-force --force
assert_eq \
  "--save --force (exit code)" \
  "0" \
  "$code"
assert_contains \
  "--save --force (stderr)" \
  "Saved as \"tmp-test-force\"" \
  "$out"

# 19: new outputs template
run_cmd out code node "$CLI" new
assert_eq \
  "new (exit code)" \
  "0" \
  "$code"
assert_contains \
  "new (template content)" \
  "export default" \
  "$out"

# 20: run <name>
assert_eq \
  "run tmp-test-f" \
  "HELLO" \
  "$(echo "hello" | node "$CLI" run tmp-test-f)"

# 20b: run <name> passes only the args after <name>
run_cmd out code node "$CLI" -e '(l, i, u, a) => [a.$1, a.label, a.$2].join("|")' --save tmp-test-args
assert_eq \
  "run passthrough (\$1, --label, no \$2)" \
  "Bla|truc|" \
  "$(echo "hello" | node "$CLI" run tmp-test-args Bla --label=truc)"

run_cmd out code node "$CLI" -e '(l, i, u, a) => [a.f, a.force].join("|")' --save tmp-test-rootopts
assert_eq \
  "run passthrough (root option names reach the transform)" \
  "3|true" \
  "$(echo "hello" | node "$CLI" run tmp-test-rootopts -f 3 --force)"

# 20c: list with no registry folder is read-only
EMPTY_HOME="$TEST_HOME/empty-home"
mkdir -p "$EMPTY_HOME"
run_cmd out code env HOME="$EMPTY_HOME" node "$CLI" list
assert_eq "list with no registry (output)" "No saved transforms." "$out"
assert_eq "list with no registry (exit code)" "0" "$code"
assert_eq "list does not create the registry folder" \
  "no" "$([ -e "$EMPTY_HOME/.pipe-line-mapper" ] && echo yes || echo no)"

# 21: list
run_cmd out code node "$CLI" list
assert_eq \
  "list (exit code)" \
  "0" \
  "$code"
assert_contains \
  "list shows tmp-test-f" \
  "tmp-test-f" \
  "$out"
assert_contains \
  "list shows tmp-test-e" \
  "tmp-test-e" \
  "$out"
assert_contains \
  "list shows tmp-test-desc" \
  "tmp-test-desc" \
  "$out"

# 22: view <name>
run_cmd out code node "$CLI" view tmp-test-f
assert_eq \
  "view tmp-test-f (exit code)" \
  "0" \
  "$code"
assert_contains \
  "view tmp-test-f (content)" \
  "line.toUpperCase()" \
  "$out"

# 23: desc <name> <text>
run_cmd out code node "$CLI" desc tmp-test-desc "updated description"
assert_eq \
  "desc (exit code)" \
  "0" \
  "$code"
assert_contains \
  "desc (stderr)" \
  'Updated description for "tmp-test-desc"' \
  "$out"

# 24: list after desc (verify description updated)
run_cmd out code node "$CLI" list
assert_contains \
  "list shows updated description" \
  "updated description" \
  "$out"

# 25: registry writes go to the temp home
assert_eq \
  "registry lives in temp HOME" \
  "yes" \
  "$([ -f "$TEST_HOME/.pipe-line-mapper/tmp-test-f.js" ] && echo yes || echo no)"

# ═══════════════════════════════════════════════════════════════════════════
# Errors: one line, exit 1, no stack trace
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── Errors ──"
echo ""

# Printed after every usage error; runtime errors stay one line.
HINT="(run 'pipe-line-mapper --help' for usage)"

run_cmd out code node "$CLI" run tmp-missing
assert_error "run <missing>" 'error: transform "tmp-missing" not found' "$out" "$code"

run_cmd out code node "$CLI" -e '(line) => line' --save tmp-test-f
assert_error "--save existing without --force" \
  'error: transform "tmp-test-f" already exists (use --force to overwrite)' "$out" "$code"

run_pipe out code $'a\n' node "$CLI" -e '(line) =>'
assert_contains "invalid -e (message)" "error: invalid inline expression:" "$out"
assert_error "invalid -e (one line)" "$(head -n1 <<<"$out")" "$out" "$code"

run_cmd out code node "$CLI" -e '(line) =>' --save tmp-bad-expr
assert_contains "invalid -e on --save (message)" "error: invalid inline expression:" "$out"
assert_error "invalid -e on --save (one line)" "$(head -n1 <<<"$out")" "$out" "$code"
assert_eq "invalid -e on --save wrote no file" \
  "no" "$([ -e "$TEST_HOME/.pipe-line-mapper/tmp-bad-expr.js" ] && echo yes || echo no)"
assert_eq "invalid -e on --save is not listed" \
  "no" "$(node "$CLI" list | grep -q '^tmp-bad-expr ' && echo yes || echo no)"

run_pipe out code $'a\n' node "$CLI" -f "$PROJECT_DIR/test/does-not-exist.js"
assert_error "missing -f file" \
  "error: file not found: \"$PROJECT_DIR/test/does-not-exist.js\"" "$out" "$code"

run_cmd out code node "$CLI" -f "$PROJECT_DIR/test/does-not-exist.js" --save tmp-nofile
assert_error "missing -f file on --save" \
  "error: file not found: \"$PROJECT_DIR/test/does-not-exist.js\"" "$out" "$code"

assert_eq "-f accepts .mjs" "mjs:hi" "$(echo hi | node "$CLI" -f "$PROJECT_DIR/test/esm.mjs")"
run_cmd out code node "$CLI" -f "$PROJECT_DIR/README.md"
assert_error "-f rejects other extensions" \
  "error: only .js and .mjs files are supported, got \"$PROJECT_DIR/README.md\"" "$out" "$code"
run_cmd out code node "$CLI" -f "$PROJECT_DIR/README.md" --save=tmp-not-js
assert_error "--save with -f rejects other extensions" \
  "error: only .js and .mjs files are supported, got \"$PROJECT_DIR/README.md\"" "$out" "$code"
assert_eq "--save with a non-JS -f file wrote no file" \
  "no" "$([ -e "$TEST_HOME/.pipe-line-mapper/tmp-not-js.js" ] && echo yes || echo no)"

run_pipe out code $'a\nb\nc\nd\n' node "$CLI" -e '(line, i) => { if (i === 2) throw new Error("boom"); return line; }'
assert_eq "throwing transform (exit code)" "1" "$code"
assert_eq "throwing transform (output)" $'a\nb\nerror: transform failed on line 3: boom' "$out"

run_pipe out code $'a\nb\nc\nd\n' node "$CLI" -e 'async (line, i) => { if (i === 2) throw new Error("boom"); return line; }'
assert_eq "rejecting async transform (exit code)" "1" "$code"
assert_eq "rejecting async transform (output)" $'a\nb\nerror: transform failed on line 3: boom' "$out"

run_pipe out code $'a\n' node "$CLI" -e '(line) => { throw "boom"; }'
assert_error "non-Error throw" "error: transform failed on line 1: boom" "$out" "$code"

run_cmd out code node "$CLI"
assert_error "usage: neither -f nor -e" \
  "error: required option '-f, --file <path>' or '-e, --expr <code>'"$'\n'"$HINT" "$out" "$code"

run_cmd out code node "$CLI" -f x.js -e 'l => l'
assert_error "usage: both -f and -e" \
  "error: '-f' and '-e' are mutually exclusive — use one or the other"$'\n'"$HINT" "$out" "$code"

# Logs if evaluated, so these also check nothing ran.
noisy_expr='(console.log("ran"), (line) => line)'
run_pipe out code $'hello\n' node "$CLI" -e "$noisy_expr" --desc x
assert_error "usage: -e --desc without --save" \
  "error: '--desc' requires '--save'"$'\n'"$HINT" "$out" "$code"
run_pipe out code $'hello\n' node "$CLI" -f "$PROJECT_DIR/test/toUpperCaseDefault.js" --desc x
assert_error "usage: -f --desc without --save" \
  "error: '--desc' requires '--save'"$'\n'"$HINT" "$out" "$code"
run_pipe out code $'hello\n' node "$CLI" -e "$noisy_expr" --force
assert_error "usage: --force without --save" \
  "error: '--force' requires '--save'"$'\n'"$HINT" "$out" "$code"

run_cmd out code node "$CLI" --save tmp-x list
assert_error "usage: root option before list" \
  "error: '--save' can't be used with the 'list' command"$'\n'"$HINT" "$out" "$code"
run_cmd out code node "$CLI" --force --save tmp-x list
assert_error "usage: the first root option before a subcommand is named" \
  "error: '--force' can't be used with the 'list' command"$'\n'"$HINT" "$out" "$code"
run_cmd out code node "$CLI" --help
assert_contains "--help lists the subcommands" "Commands:" "$out"
assert_eq "--help (exit code)" "0" "$code"
assert_contains "--help lists the help topics" "Help topics (pipe-line-mapper help <topic>):" "$out"
assert_contains "--help shows examples" "Examples:" "$out"
run_cmd out code node "$CLI" help
assert_contains "help with no topic prints the root help" "Help topics" "$out"
assert_eq "help with no topic (exit code)" "0" "$code"
for topic in transforms args registry; do
  run_cmd out code node "$CLI" help "$topic"
  assert_eq "help $topic (exit code)" "0" "$code"
done
run_cmd out code node "$CLI" help transforms
assert_contains "help transforms documents util" "shellExec(command)" "$out"
run_cmd out code node "$CLI" help args
assert_contains "help args documents --no-x" 'args.color = "false"' "$out"
run_cmd out code node "$CLI" help registry
assert_contains "help registry names the registry dir" "~/.pipe-line-mapper/" "$out"
run_cmd out code node "$CLI" help desc
assert_contains "help <command> prints that command's help" "Usage: pipe-line-mapper desc" "$out"
assert_contains "help <command> includes its details" "An empty description clears it." "$out"
run_cmd out code node "$CLI" new --help
assert_contains "new --help shows the template" "$(head -1 <<<"$(node "$CLI" new)")" "$out"
run_cmd out code node "$CLI" help bogus
assert_error "usage: unknown help topic" \
  "error: unknown help topic 'bogus' (topics: transforms, args, registry; or a command name)"$'\n'"$HINT" "$out" "$code"
run_cmd out code node "$CLI" --save tmp-x list --help
assert_contains "subcommand --help still wins over root options" "Usage: pipe-line-mapper list" "$out"
assert_eq "subcommand --help after root options (exit code)" "0" "$code"
assert_eq "--version prints the package version" \
  "$(node -p "require('$PROJECT_DIR/package.json').version")" "$(node "$CLI" --version)"

run_cmd out code node "$CLI" run
assert_error "usage: commander error (run without <name>)" \
  "error: missing required argument 'name'"$'\n'"$HINT" "$out" "$code"

# ═══════════════════════════════════════════════════════════════════════════
# Saved-name validation
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── Saved names ──"
echo ""

NAME_ERR='must match ^[A-Za-z0-9_][A-Za-z0-9_-]*$ (letters, digits, "_" and "-", not starting with "-")'

empty_save_expr='(() => { console.error("initialized"); return line => line.toUpperCase(); })()'
run_pipe out code $'hello\n' node "$CLI" -e "$empty_save_expr" --save=
assert_error "--save= rejects an empty name without executing the expression" \
  "error: invalid transform name \"\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"
run_pipe out code $'hello\n' node "$CLI" -e "$empty_save_expr" --save ''
assert_error "--save with an empty argument does not execute the expression" \
  "error: invalid transform name \"\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"
run_cmd out code node "$CLI" -f "$PROJECT_DIR/test/does-not-exist.js" --save ''
assert_error "empty --save name is checked before reading the file" \
  "error: invalid transform name \"\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"
assert_eq "empty --save name writes no registry entry" \
  "no" "$([ -e "$TEST_HOME/.pipe-line-mapper/.js" ] && echo yes || echo no)"

run_cmd out code node "$CLI" -e '(line) => line' --save ../escaped
assert_error "--save ../escaped rejected" \
  "error: invalid transform name \"../escaped\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"
assert_eq "--save ../escaped wrote nothing outside the registry" \
  "no" "$([ -e "$TEST_HOME/escaped.js" ] && echo yes || echo no)"

run_cmd out code node "$CLI" -f "$PROJECT_DIR/test/does-not-exist.js" --save ../escaped
assert_error "--save checks the name before reading the -f file" \
  "error: invalid transform name \"../escaped\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"

# Leading "-" reads as an option.
for dash_name in -- -x; do
  run_cmd out code node "$CLI" -e '(line) => line' --save "$dash_name"
  assert_error "--save $dash_name rejected" \
    "error: invalid transform name \"$dash_name\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"
  assert_eq "--save $dash_name wrote no registry entry" \
    "no" "$([ -e "$TEST_HOME/.pipe-line-mapper/$dash_name.js" ] && echo yes || echo no)"
done

for cmd in run view rm desc; do
  run_cmd out code node "$CLI" $cmd "a/b"
  assert_error "$cmd rejects invalid name" \
    "error: invalid transform name \"a/b\": $NAME_ERR"$'\n'"$HINT" "$out" "$code"
done

run_cmd out code node "$CLI" -e '(line) => line + "!"' --save Ok_name-2
assert_eq "valid name (letters, digits, _ and -) saves" "0" "$code"
assert_eq "valid name runs" "hi!" "$(echo "hi" | node "$CLI" run Ok_name-2)"

# ═══════════════════════════════════════════════════════════════════════════
# Argument values kept as typed
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── Argument parsing ──"
echo ""

# Print the args object the transform receives, as JSON.
args_of() {
  echo "x" | node "$CLI" -e '(l, i, u, a) => JSON.stringify(a)' "$@"
}

assert_eq "positional 007 stays \"007\"" '{"$1":"007"}' "$(args_of 007)"
assert_eq "--zip=01234 stays \"01234\"" '{"zip":"01234"}' "$(args_of --zip=01234)"
assert_eq "-n 05 stays \"05\"" '{"n":"05"}' "$(args_of -n 05)"
assert_eq "repeated flag: last wins" '{"x":"2"}' "$(args_of --x=1 --x=2)"
assert_eq "--verbose is \"true\"" '{"verbose":"true"}' "$(args_of --verbose)"
assert_eq "-v is \"true\"" '{"v":"true"}' "$(args_of -v)"
assert_eq "-abc sets a, b, c to \"true\"" '{"a":"true","b":"true","c":"true"}' "$(args_of -abc)"
assert_eq "--label truc" '{"label":"truc"}' "$(args_of --label truc)"
assert_eq "--label=truc" '{"label":"truc"}' "$(args_of --label=truc)"
assert_eq "--no-color gives color=\"false\"" '{"color":"false"}' "$(args_of --no-color)"

# Preserve the end-of-options marker through both CLI parsers.
args_expr='(line, index, util, args) => JSON.stringify(args)'
printf 'export default %s;\n' "$args_expr" > "$TEST_HOME/args.mjs"
node "$CLI" -e "$args_expr" --save tmp-literal-args 2>/dev/null
for mode in inline file saved; do
  case "$mode" in
    inline) invocation=(node "$CLI" -e "$args_expr") ;;
    file) invocation=(node "$CLI" -f "$TEST_HOME/args.mjs") ;;
    saved) invocation=(node "$CLI" run tmp-literal-args) ;;
  esac
  assert_eq "$mode: -- keeps an option-shaped argument literal" \
    '{"$1":"--label=truc"}' \
    "$(echo x | "${invocation[@]}" -- --label=truc)"
  assert_eq "$mode: -- preserves preceding positional arguments" \
    '{"$1":"prefix","$2":"--label=truc"}' \
    "$(echo x | "${invocation[@]}" prefix -- --label=truc)"
  assert_eq "$mode: -- after a transform option is preserved once" \
    '{"$1":"--label=literal","label":"parsed"}' \
    "$(echo x | "${invocation[@]}" --label=parsed -- --label=literal)"
  assert_eq "$mode: CLI flags and later -- tokens stay literal" \
    '{"$1":"--help","$2":"--save=literal","$3":"-f","$4":"--","$5":"007"}' \
    "$(echo x | "${invocation[@]}" -- --help --save=literal -f -- 007)"
  assert_eq "$mode: trailing -- adds no positional argument" \
    '{}' "$(echo x | "${invocation[@]}" --)"
done
assert_eq "-f passes a subcommand name to the transform" \
  '{"$1":"rm"}' "$(echo x | node "$CLI" -f "$TEST_HOME/args.mjs" rm)"
assert_eq "-e passes a subcommand name to the transform" \
  '{"$1":"list"}' "$(args_of list)"
run_pipe out code x node "$CLI" -e "$args_expr" --desc -- --label=truc
assert_error "-- as a --desc value during a run is a usage error" \
  "error: '--desc' requires '--save'"$'\n'"$HINT" "$out" "$code"
run_pipe out code x node "$CLI" -e "$args_expr" --desc -- -- --label=truc
assert_error "-- as a --desc value before a delimiter is a usage error" \
  "error: '--desc' requires '--save'"$'\n'"$HINT" "$out" "$code"
assert_eq "run accepts the name after -- and keeps following arguments literal" \
  '{"$1":"--label=truc"}' \
  "$(echo x | node "$CLI" run -- tmp-literal-args --label=truc)"
run_pipe out code x node "$CLI" --desc -- run tmp-literal-args -- --label=truc
assert_error "a root option before run is a usage error" \
  "error: '--desc' can't be used with the 'run' command"$'\n'"$HINT" "$out" "$code"

# ═══════════════════════════════════════════════════════════════════════════
# Saved descriptions
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── Saved descriptions ──"
echo ""

# Description column of one `list` row.
desc_of() {
  node "$CLI" list | awk -v n="$1" '$1 == n { sub(/^[^ ]+ +/, ""); print }'
}

node "$CLI" -f "$PROJECT_DIR/test/toUpperCaseDefault.js" --save tmp-desc-f --desc "from flag" 2>/dev/null
assert_eq "-f --desc is saved" "from flag" "$(desc_of tmp-desc-f)"
assert_eq "-f --desc transform still runs" "HI" "$(echo hi | node "$CLI" run tmp-desc-f)"

node "$CLI" -f "$PROJECT_DIR/test/uppercaseFilterSkip.js" --save tmp-desc-over --desc "override" 2>/dev/null
assert_eq "-f --desc replaces the file's top comment" "override" "$(desc_of tmp-desc-over)"

node "$CLI" -f "$PROJECT_DIR/test/uppercaseFilterSkip.js" --save tmp-desc-lead 2>/dev/null
assert_eq "-f without --desc uses the leading comment" \
  'Returns undefined for lines containing "skip" (filtered out),' "$(desc_of tmp-desc-lead)"

node "$CLI" -e '(line) => line' --save tmp-desc-none 2>/dev/null
assert_eq "-e without --desc writes no placeholder comment" \
  $'export default (\n(line) => line\n);' "$(node "$CLI" view tmp-desc-none)"
assert_eq "-e without --desc lists the empty marker" "(no description)" "$(desc_of tmp-desc-none)"

node "$CLI" -e '(line) => line' --save tmp-desc-clear --desc "to be cleared" 2>/dev/null
node "$CLI" desc tmp-desc-clear "" 2>/dev/null
assert_eq "desc \"\" lists the empty marker" "(no description)" "$(desc_of tmp-desc-clear)"
assert_eq "desc \"\" removes the comment" \
  $'export default (\n(line) => line\n);' "$(node "$CLI" view tmp-desc-clear)"

node "$CLI" -e '(line) => line' --save tmp-desc-blank --desc "to be cleared" 2>/dev/null
node "$CLI" desc tmp-desc-blank "   " 2>/dev/null
assert_eq "whitespace-only desc removes the comment" \
  $'export default (\n(line) => line\n);' "$(node "$CLI" view tmp-desc-blank)"

node "$CLI" -e '(line) => line' --save tmp-desc-empty --desc "" 2>/dev/null
assert_eq "--save --desc \"\" writes no comment" \
  $'export default (\n(line) => line\n);' "$(node "$CLI" view tmp-desc-empty)"
assert_eq "--save --desc \"\" lists the empty marker" "(no description)" "$(desc_of tmp-desc-empty)"

node "$CLI" -e '(line) => line' --save tmp-desc-pad --desc "  padded  " 2>/dev/null
assert_eq "--desc is trimmed when written" \
  "// padded" "$(node "$CLI" view tmp-desc-pad | head -n1)"

node "$CLI" -f "$PROJECT_DIR/test/innerComment.js" --save tmp-desc-inner 2>/dev/null
assert_eq "a comment inside the body is not a description" "(no description)" "$(desc_of tmp-desc-inner)"

node "$CLI" -f "$PROJECT_DIR/test/blockComment.js" --save tmp-desc-block 2>/dev/null
assert_eq "leading block comment wins over a later // line" "Block desc" "$(desc_of tmp-desc-block)"

# A shebang must stay first when descriptions are added, changed, or cleared.
cat > "$TEST_HOME/shebang.mjs" <<'JS'
#!/usr/bin/env node
// Original description
export default line => line.toUpperCase();
JS
assert_eq "shebang file runs directly" "HI" \
  "$(echo hi | node "$CLI" -f "$TEST_HOME/shebang.mjs")"
node "$CLI" -f "$TEST_HOME/shebang.mjs" --save tmp-shebang --desc "Saved description" 2>/dev/null
assert_eq "save preserves the shebang as the first line" "#!/usr/bin/env node" \
  "$(node "$CLI" view tmp-shebang | head -n1)"
assert_eq "description after a shebang is listed" "Saved description" "$(desc_of tmp-shebang)"
assert_eq "shebang transform runs after save with --desc" "HI" \
  "$(echo hi | node "$CLI" run tmp-shebang)"

node "$CLI" -f "$TEST_HOME/shebang.mjs" --save tmp-shebang-update 2>/dev/null
assert_eq "description after an imported shebang is listed" "Original description" "$(desc_of tmp-shebang-update)"
node "$CLI" desc tmp-shebang-update "Updated description" 2>/dev/null
assert_eq "description after a shebang can be updated" "Updated description" "$(desc_of tmp-shebang-update)"
assert_eq "shebang transform runs after desc" "HI" \
  "$(echo hi | node "$CLI" run tmp-shebang-update)"
node "$CLI" desc tmp-shebang-update "" 2>/dev/null
assert_eq "description after a shebang can be cleared" "(no description)" "$(desc_of tmp-shebang-update)"
assert_eq "clearing a description preserves the shebang" "#!/usr/bin/env node" \
  "$(node "$CLI" view tmp-shebang-update | head -n1)"
assert_eq "shebang transform runs after clearing its description" "HI" \
  "$(echo hi | node "$CLI" run tmp-shebang-update)"

# Block descriptions need not occupy a separate line from the transform.
printf '%s\n' '/* Original description */ export default line => line.toUpperCase();' > "$TEST_HOME/inline-comment.mjs"
node "$CLI" -f "$TEST_HOME/inline-comment.mjs" --save tmp-inline-clear 2>/dev/null
node "$CLI" desc tmp-inline-clear "" 2>/dev/null
assert_eq "same-line block description clears" "(no description)" "$(desc_of tmp-inline-clear)"
assert_eq "clearing a same-line block description preserves the transform" "HI" \
  "$(echo hi | node "$CLI" run tmp-inline-clear)"

node "$CLI" -f "$TEST_HOME/inline-comment.mjs" --save tmp-inline-replace 2>/dev/null
node "$CLI" desc tmp-inline-replace "Replacement" 2>/dev/null
assert_eq "same-line block description can be replaced" "Replacement" "$(desc_of tmp-inline-replace)"
node "$CLI" desc tmp-inline-replace "" 2>/dev/null
assert_eq "clearing a replacement does not restore the old block description" "(no description)" "$(desc_of tmp-inline-replace)"
assert_eq "replacing and clearing a same-line block description preserves the transform" "HI" \
  "$(echo hi | node "$CLI" run tmp-inline-replace)"

node "$CLI" -f "$TEST_HOME/inline-comment.mjs" --save tmp-inline-empty --desc "" 2>/dev/null
assert_eq "--save --desc clears a same-line block description" "(no description)" "$(desc_of tmp-inline-empty)"
assert_eq "save with an empty description preserves same-line code" "HI" \
  "$(echo hi | node "$CLI" run tmp-inline-empty)"

node "$CLI" -e '(line) => line' --save tmp-desc-keep --desc "kept" 2>/dev/null
run_cmd out code node "$CLI" desc tmp-desc-keep
assert_error "desc without text and no terminal is a usage error" \
  "error: a description is required when stdin is not a terminal"$'\n'"$HINT" "$out" "$code"
assert_eq "desc without text and no terminal keeps the description" "kept" "$(desc_of tmp-desc-keep)"

# Saving must not read stdin: with an open, silent stdin it would hang.
set +e
out="$(timeout 3 node "$CLI" -e '(line) => line' --save tmp-desc-noprompt 2>&1 < <(sleep 5))"
code=$?
set -e
assert_eq "saving never waits for input" "0" "$code"

# ═══════════════════════════════════════════════════════════════════════════
# Public API
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── Public API ──"
echo ""

assert_eq "runtime exports" "pipeLineMapper,shellExec" \
  "$(node -e 'import("'"$PROJECT_DIR"'/dist/index.js").then(m => console.log(Object.keys(m).sort().join()))')"
# Exports of the generated declarations, read with the TypeScript checker.
declared_exports() {
  (cd "$PROJECT_DIR" && node --input-type=module -e '
    import ts from "typescript";
    const file = "dist/index.d.ts";
    const program = ts.createProgram([file], {});
    const checker = program.getTypeChecker();
    const mod = checker.getSymbolAtLocation(program.getSourceFile(file));
    console.log(checker.getExportsOfModule(mod).map((s) => s.name).sort().join());
  ')
}
assert_eq "declared exports" "ParsedArgs,TransformFn,Util,pipeLineMapper,shellExec" "$(declared_exports)"

# ═══════════════════════════════════════════════════════════════════════════
# README examples (run from the project root, against an empty registry)
# ═══════════════════════════════════════════════════════════════════════════

echo ""
echo "── README examples ──"
echo ""

README_HOME="$TEST_HOME/readme"
mkdir -p "$README_HOME"
pipe-line-mapper() { (cd "$PROJECT_DIR" && HOME="$README_HOME" node "$CLI" "$@"); }

assert_eq "README: -f examples/toUpperCase.js" "HELLO" \
  "$(echo "hello" | pipe-line-mapper -f examples/toUpperCase.js)"
assert_eq "README: -e inline" "HELLO" \
  "$(echo "hello" | pipe-line-mapper -e '(line) => line.toUpperCase()')"
assert_eq "README: lodash util" $'Hello\nSkip this\nWorld' \
  "$(printf 'hello\nskip this\nworld\n' | pipe-line-mapper -e '(line, i, { _ }) => _.capitalize(line)')"
assert_eq "README: filter" $'HELLO\nWORLD' \
  "$(printf 'hello\nskip this\nworld\n' | pipe-line-mapper -e '(line) => line.includes("skip") ? undefined : line.toUpperCase()')"
assert_eq "README: async transform" $'A\nB' \
  "$(printf 'a\nb\n' | pipe-line-mapper -e 'async (line) => (await Promise.resolve(line)).toUpperCase()')"
assert_eq "README: extra arguments" "WARN - api - abc" \
  "$(echo "abc" | pipe-line-mapper -f examples/withArgs.js WARN --label=api)"
assert_eq "README: new prints the documented template" \
  "$(awk '/^```js$/ { on = 1; next } on && /^```$/ { exit } on' "$PROJECT_DIR/README.md")" \
  "$(pipe-line-mapper new)"

pipe-line-mapper -f examples/toUpperCase.js --save=upper --desc "Uppercases each line" 2>/dev/null
pipe-line-mapper -e '(line) => line.toLowerCase()' --save=lower --desc "Lowercases" 2>/dev/null
assert_eq "README: list" \
  $'Name   Description\n-----  --------------------\nlower  Lowercases\nupper  Uppercases each line' \
  "$(pipe-line-mapper list)"
assert_eq "README: view upper" \
  $'// Uppercases each line\nexport function transform(line) {\n  return line.toUpperCase();\n}' \
  "$(pipe-line-mapper view upper)"
assert_eq "README: run upper" "HELLO" "$(echo "hello" | pipe-line-mapper run upper)"
pipe-line-mapper -e '(line, i, u, args) => `${args.$1} - ${args.label} - ${line}`' --save=tag 2>/dev/null
assert_eq "README: run with extra arguments" "WARN - api - abc" \
  "$(echo "abc" | pipe-line-mapper run tag WARN --label=api)"
pipe-line-mapper desc upper "Uppercases every line" 2>/dev/null
assert_contains "README: desc" "upper  Uppercases every line" "$(pipe-line-mapper list)"
pipe-line-mapper rm lower 2>/dev/null
assert_eq "README: rm" "no" "$(pipe-line-mapper list | grep -q '^lower ' && echo yes || echo no)"

assert_eq "README: programmatic example" "WARN - api - HELLO" \
  "$(cd "$PROJECT_DIR" && echo "hello" | node examples/programmatic.js WARN --label=api)"

assert_eq "README: programmatic example type-checks" "" \
  "$(cd "$PROJECT_DIR" && node_modules/.bin/tsc --noEmit --allowJs --checkJs --strict \
       --module nodenext --moduleResolution nodenext --skipLibCheck examples/programmatic.js 2>&1)"

unset -f pipe-line-mapper

# Publication-readiness regressions, through the public CLI.
for command in new list view run rm desc help; do
  for selector in -e -f; do
    if [ "$selector" = -e ]; then
      transform='(l, i, u, a) => a.$1'
    else
      transform="$PROJECT_DIR/test/withArgs.js"
    fi
    assert_eq "$selector passes command-shaped argument $command" "$command" \
      "$(echo x | node "$CLI" "$selector" "$transform" "$command")"
  done
done
node "$CLI" -e 'l => l' --save dispatch-keep 2>/dev/null
for selector in -e -f; do
  if [ "$selector" = -e ]; then transform='(l, i, u, a) => a.$1'; else transform="$PROJECT_DIR/test/withArgs.js"; fi
  assert_eq "$selector rm is an argument" "rm" \
    "$(echo x | node "$CLI" "$selector" "$transform" rm dispatch-keep)"
  assert_eq "$selector leaves saved transform intact" "x" \
    "$(echo x | node "$CLI" run dispatch-keep)"
done
assert_eq "empty equals argument" '{"label":""}' "$(args_of --label=)"
assert_eq "empty separate argument" '{"label":""}' "$(args_of --label '')"
assert_eq "last repeated argument empty" '{"label":""}' "$(args_of --label=first --label=)"
assert_eq "last repeated argument bare" '{"label":"true"}' "$(args_of --label= --label)"
assert_eq "empty positional argument" '{"$1":""}' "$(args_of '')"

node "$CLI" -e 'l => l' --save multiline --desc $'first line\nsecond line' 2>/dev/null
assert_eq "multiline save description stays runnable" "x" "$(echo x | node "$CLI" run multiline)"
assert_eq "multiline save description is visible" "first line second line" "$(desc_of multiline)"
node "$CLI" desc multiline $'changed\r\nsecond\u2028third\u2029fourth' 2>/dev/null
assert_eq "multiline update stays runnable" "x" "$(echo x | node "$CLI" run multiline)"
assert_eq "multiline update is visible" "changed second third fourth" "$(desc_of multiline)"
node "$CLI" desc multiline '' 2>/dev/null
assert_eq "multiline description clears" "(no description)" "$(desc_of multiline)"
assert_eq "cleared transform still runs" "x" "$(echo x | node "$CLI" run multiline)"

counter='(() => { console.error("initialized"); let n = 0; return () => String(++n); })()'
run_cmd out code node "$CLI" -e "$counter" --save counter
assert_eq "saving does not initialize expression" $'Saved as "counter".\nRun with: pipe-line-mapper run counter' "$out"
run_pipe out code $'x\ny\n' node "$CLI" -e "$counter"
assert_eq "inline initialization and closure state" $'initialized\n1\n2' "$out"
assert_eq "inline counter succeeds" "0" "$code"
run_pipe out code $'x\ny\n' node "$CLI" run counter
assert_eq "saved initialization and closure state" $'initialized\n1\n2' "$out"
assert_eq "saved counter succeeds" "0" "$code"
run_pipe out code $'x\n' node "$CLI" -e '42'
assert_error "non-function expression" 'error: inline expression must evaluate to a function' "$out" "$code"

# Saving must preserve expression grammar, including a trailing line comment.
for expression_kind in bound comma commented; do
  case "$expression_kind" in
    bound) expression='function(line) { return line.toUpperCase(); }.bind(null)' ;;
    comma) expression='0, line => line.toUpperCase()' ;;
    commented) expression='line => line.toUpperCase() // uppercase' ;;
  esac
  run_pipe out code $'hi\n' node "$CLI" -e "$expression"
  assert_eq "$expression_kind expression runs inline" "HI" "$out"
  assert_eq "$expression_kind inline expression succeeds" "0" "$code"
  run_cmd out code node "$CLI" -e "$expression" --save "tmp-expr-$expression_kind"
  assert_eq "$expression_kind expression saves" "0" "$code"
  run_pipe out code $'hi\n' node "$CLI" run "tmp-expr-$expression_kind"
  assert_eq "$expression_kind saved expression produces the same output" "HI" "$out"
  assert_eq "$expression_kind saved expression succeeds" "0" "$code"
done

# ── Summary ────────────────────────────────────────────────────────────────

echo ""
echo "---"
echo -e "Total: $((PASS + FAIL))  |  ${GREEN}Passed: $PASS${NC}  |  ${RED}Failed: $FAIL${NC}"
echo ""

if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
