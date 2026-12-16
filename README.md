# pipe-line-mapper

[![Test](https://github.com/stanko-arbutina/pipe-line-mapper/actions/workflows/test.yml/badge.svg)](https://github.com/stanko-arbutina/pipe-line-mapper/actions/workflows/test.yml)

The idea is shell line transform like awk or sed, but with Javascript syntax, `lodash` at hand, and reusable templates.

![Demo: filtering a log with an inline transform, using lodash, then saving a transform and running it by name with an argument](demo/demo.gif)

## Installation


```bash
npm install -g @stanko-arbutina/pipe-line-mapper
```
or 

```bash
echo "hello" | npx @stanko-arbutina/pipe-line-mapper -e 'line => line.toUpperCase()'
```



## Usage

- [CLI](#cli)
- [Transform registry](#transform-registry)
- [Programmatic](#programmatic)
- [Argument syntax](#argument-syntax)
- [Util helpers](#util-helpers)

### CLI

Everything below is also in the CLI: `pipe-line-mapper --help` for an overview, `pipe-line-mapper <command> --help` for a command, and `pipe-line-mapper help <topic>` for the topics `transforms`, `args` and `registry`.

**Uppercase every line from a file:**

```bash
# examples/toUpperCase.js:
#   export function transform(line) {
#     return line.toUpperCase();
#   }
echo "hello" | pipe-line-mapper -f examples/toUpperCase.js
# HELLO
```

**Inline expression for quick one-liners:**

```bash
echo "hello" | pipe-line-mapper -e '(line) => line.toUpperCase()'
# HELLO
```

**With lodash util:**

```bash
printf 'hello\nskip this\nworld\n' | pipe-line-mapper -e '(line, i, { _ }) => _.capitalize(line)'
# Hello
# Skip this
# World
```

**Filter out lines (return undefined to skip):**

```bash
printf 'hello\nskip this\nworld\n' | pipe-line-mapper -e '(line) => line.includes("skip") ? undefined : line.toUpperCase()'
# HELLO
# WORLD
```

**Pass extra arguments to your transform:**

```bash
# examples/withArgs.js:
#   export default (line, index, util, args) => `${args.$1} - ${args.label} - ${line}`;
echo "abc" | pipe-line-mapper -f examples/withArgs.js WARN --label=api
# WARN - api - abc
```

**Generate a template:**

```bash
pipe-line-mapper new > my-transform.js
```

```js
// pipe-line-mapper transform
// Return undefined to filter out a line.
export default (line, index, { _, shellExec }, args) => {
  // TODO
  return line;
};
```

The transform receives `(line, index, util, args) => string | undefined | Promise<string | undefined>`. Files (`.js` or `.mjs`) must export it as a named `transform` or default export. Only `undefined` skips a line; any other value, including `null`, is printed as text.

Transforms can be async. Lines are processed one at a time, so output stays in input order:

```bash
printf 'a\nb\n' | pipe-line-mapper -e 'async (line) => (await Promise.resolve(line)).toUpperCase()'
# A
# B
```

### Transform registry

Save transforms for later reuse (does not run). Stored in `~/.pipe-line-mapper/`.

```bash
# Save from a file
pipe-line-mapper -f examples/toUpperCase.js --save=upper --desc "Uppercases each line"

# Save an inline expression
pipe-line-mapper -e '(line) => line.toLowerCase()' --save=lower --desc "Lowercases"

# List saved transforms
pipe-line-mapper list
# Name   Description
# -----  --------------------
# lower  Lowercases
# upper  Uppercases each line

# View a transform's source
pipe-line-mapper view upper
# // Uppercases each line
# export function transform(line) {
#   return line.toUpperCase();
# }

# Run a saved transform
echo "hello" | pipe-line-mapper run upper
# HELLO

# Run with extra arguments (the transform gets only what follows the name)
pipe-line-mapper -e '(line, i, u, args) => `${args.$1} - ${args.label} - ${line}`' --save=tag
echo "abc" | pipe-line-mapper run tag WARN --label=api
# WARN - api - abc

# Change a description
pipe-line-mapper desc upper "Uppercases every line"

# Delete
pipe-line-mapper rm lower
```

A description is stored as the transform file's top comment. `--desc` is optional: without it, a `-f` file's own leading comment (`//` or `/* */`) is used, and saving never prompts. Set or change it later with `desc <name> [description]`. Leave out the text to be prompted for it on a terminal; when stdin isn't a terminal, leaving it out is an error. An empty description (`desc <name> ""`, `--desc ""`, or an empty answer at the prompt) clears it. Overwrite an existing name with `--force`.

### Programmatic

```js
// examples/programmatic.js
import { pipeLineMapper } from "@stanko-arbutina/pipe-line-mapper";

pipeLineMapper((line, index, util, args) => {
  // args.$1 → first positional, args.label → --label=api
  return `${args.$1} - ${args.label} - ${line.toUpperCase()}`;
});
```

```bash
echo "hello" | node examples/programmatic.js WARN --label=api
# WARN - api - HELLO
```

Arguments are auto-parsed from `process.argv`, or passed explicitly as the second parameter.

`pipeLineMapper` returns a Promise and never calls `process.exit`. It rejects if a transform throws, and resolves normally if the reader closes early (as with `| head`).

### Argument syntax

| Form | Example | Result |
|------|---------|--------|
| Positional | `WARN` | `args.$1 = "WARN"` |
| `--key=value` | `--label=api` | `args.label = "api"` |
| `--key value` | `--label api` | `args.label = "api"` |
| `--flag` | `--verbose` | `args.verbose = "true"` |
| `-x value` | `-n 5` | `args.n = "5"` |
| `-x` | `-v` | `args.v = "true"` |
| `-xyz` | `-abc` | `args.a = args.b = args.c = "true"` |
| `--no-x` | `--no-color` | `args.color = "false"` |
| End of options | `-- --label=api` | `args.$1 = "--label=api"` |

Values are always strings, kept exactly as typed (`007` stays `"007"`). If a flag is repeated, the last value wins.

## Util helpers

| Key | Description |
|-----|-------------|
| `_` | [lodash](https://lodash.com) |
| `shellExec` | `execSync(command)`, returns trimmed stdout |


## License

MIT
