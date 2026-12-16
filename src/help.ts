import { NEW_TRANSFORM_TEMPLATE } from "./template.js";

const indent = (text: string, by = "  "): string =>
  text.replace(/^(?=.)/gm, by);

/** Appended to the root `--help`. */
export const ROOT_HELP = `
Examples:
  echo hello | pipe-line-mapper -e 'line => line.toUpperCase()'
  cat app.log | pipe-line-mapper -e 'line => line.includes("DEBUG") ? undefined : line'
  echo abc | pipe-line-mapper -f tag.js WARN --label=api
  pipe-line-mapper -e 'line => line.trim()' --save=trim --desc "Trims lines"
  cat notes.txt | pipe-line-mapper run trim

Arguments after the transform reach it as 'args'. Run
'pipe-line-mapper <command> --help' for a command's details.

Help topics (pipe-line-mapper help <topic>):
  transforms  writing a transform: signature, files, filtering, async, util
  args        how extra arguments are parsed into 'args'
  registry    saving, describing and reusing transforms
`;

/** Appended to each subcommand's `--help`, by command name. */
export const COMMAND_HELP: Record<string, string> = {
  new: `
Prints:

${indent(NEW_TRANSFORM_TEMPLATE)}
Example:
  pipe-line-mapper new > my-transform.js
`,
  run: `
Arguments after <name> reach the transform as 'args' (see
'pipe-line-mapper help args').

Examples:
  echo hello | pipe-line-mapper run upper
  echo abc | pipe-line-mapper run tag WARN --label=api
`,
  list: `
Example:
  pipe-line-mapper list
  # Name   Description
  # -----  --------------------
  # lower  Lowercases
  # upper  Uppercases each line
`,
  view: `
Example:
  pipe-line-mapper view upper
`,
  rm: `
Example:
  pipe-line-mapper rm lower
`,
  desc: `
Without [description], prompts for one on a terminal; when stdin isn't a
terminal, leaving it out is an error. An empty description clears it.

Examples:
  pipe-line-mapper desc upper "Uppercases every line"
  pipe-line-mapper desc upper ""
`,
};

/** Shown by `help <topic>`. */
export const TOPICS: Record<string, string> = {
  transforms: `A transform is called once per input line:

  (line, index, util, args) => string | undefined | Promise<string | undefined>

  line   the input line, without its line ending
  index  zero-based line number
  util   helpers:
           _          lodash (https://lodash.com)
           shellExec  shellExec(command) runs it and returns trimmed stdout
  args   extra command-line arguments (see 'pipe-line-mapper help args')

Return undefined to skip the line. Any other value, including null, is
printed as text. Transforms can be async; lines are processed one at a
time, so output stays in input order.

Give the transform inline with -e, or as a .js or .mjs file with -f that
exports it as a named 'transform' or a default export:

  export default (line, index, { _, shellExec }, args) => line.toUpperCase();

'pipe-line-mapper new' prints a starter file.

Examples:
  echo hello | pipe-line-mapper -e '(line) => line.toUpperCase()'
  printf 'hello\\nworld\\n' | pipe-line-mapper -e '(line, i, { _ }) => _.capitalize(line)'
  printf 'a\\nskip\\nb\\n' | pipe-line-mapper -e 'line => line === "skip" ? undefined : line'
  printf 'a\\nb\\n' | pipe-line-mapper -e '(line, i) => \`\${i + 1}: \${line}\`'
  printf 'a\\nb\\n' | pipe-line-mapper -e 'async (line) => (await Promise.resolve(line)).toUpperCase()'
`,
  args: `Arguments after the transform (-f/-e, or 'run <name>') are parsed into
'args', the transform's fourth parameter:

  Form           Example          Result
  Positional     WARN             args.$1 = "WARN"
  --key=value    --label=api      args.label = "api"
  --key value    --label api      args.label = "api"
  --flag         --verbose        args.verbose = "true"
  -x value       -n 5             args.n = "5"
  -x             -v               args.v = "true"
  -xyz           -abc             args.a = args.b = args.c = "true"
  --no-x         --no-color       args.color = "false"
  End of options -- --label=api   args.$1 = "--label=api"

Values are always strings, kept exactly as typed (007 stays "007"). If a
flag is repeated, the last value wins.

Example:
  # tag.js: export default (line, i, util, args) => \`\${args.$1} - \${args.label} - \${line}\`;
  echo abc | pipe-line-mapper -f tag.js WARN --label=api
  # WARN - api - abc
`,
  registry: `Saved transforms live in ~/.pipe-line-mapper/ and run by name.

Save a transform with --save=<name> instead of running it:

  pipe-line-mapper -f upper.js --save=upper --desc "Uppercases each line"
  pipe-line-mapper -e '(line) => line.toLowerCase()' --save=lower

A description is stored as the saved file's top comment. --desc is
optional: without it, a -f file's own leading comment (// or /* */) is
used, and saving never prompts. --desc "" saves with no description.
--force overwrites an existing name.

Then:

  list                       list saved transforms with descriptions
  view <name>                print a saved transform's source
  run <name> [args...]       run it on piped input; it gets only the
                             arguments after <name>
  desc <name> [description]  change the description; prompts on a
                             terminal if left out, "" clears it
  rm <name>                  delete it

Example:
  pipe-line-mapper -e '(line, i, u, args) => \`\${args.$1}: \${line}\`' --save=tag
  echo abc | pipe-line-mapper run tag WARN
  # WARN: abc
`,
};
