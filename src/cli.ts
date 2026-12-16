#!/usr/bin/env node
import { createRequire } from "node:module";
import { Command } from "commander";
import {
  runOrSave,
  cmdNew,
  cmdRun,
  cmdList,
  cmdView,
  cmdRm,
  cmdDesc,
} from "./cli-actions.js";
import { UsageError, USAGE_HINT } from "./errors.js";
import { ROOT_HELP, COMMAND_HELP, TOPICS } from "./help.js";

const require = createRequire(import.meta.url);
const pkg = require("../package.json");

/** `command.args`, with the first `--` in argv put back where Commander dropped it. */
function transformArguments(command: Command, skip = 0): string[] {
  const args = command.args.slice(skip);
  const argv = process.argv.slice(2);
  const delimiter = argv.indexOf("--");
  if (delimiter === -1) return args;

  // Clamped for `run -- <name>`.
  const boundary = Math.max(0, args.length - (argv.length - delimiter - 1));
  // Commander keeps `--` after an unknown option.
  if (args[boundary - 1] !== "--") args.splice(boundary, 0, "--");
  return args;
}

const program = new Command()
  .name("pipe-line-mapper")
  .description(
    "Apply a transform function to each line of piped input. " +
      "Return undefined to filter out a line.",
  )
  .usage(
    "(-f <path> | -e <code>) [options] [args...]\n" +
      "       pipe-line-mapper <command> [args...]",
  )
  .addHelpText("after", ROOT_HELP)
  .version(pkg.version)
  // Before subcommands, which copy it.
  .showHelpAfterError(USAGE_HINT)
  // So `run <name> -f x` passes -f to the transform.
  .enablePositionalOptions()
  .option(
    "-f, --file <path>",
    "path to a .js or .mjs file exporting a named 'transform' or a default function",
  )
  .option(
    "-e, --expr <code>",
    "inline transform expression, e.g. '(line) => line.toUpperCase()'; " +
      "receives (line, index, util, args); use -f for anything nontrivial",
  )
  .option("--save <name>", "save the transform to the registry instead of running")
  .option("--desc <text>", "description for the saved transform")
  .option("--force", "overwrite an existing saved transform")
  .allowUnknownOption()
  .allowExcessArguments()
  .action(async (opts, command) => {
    await runOrSave(opts, transformArguments(command));
  });

function addSubcommands(): void {
  program.command("new").description("output a template transform function to stdout").action(cmdNew);

  program
    .command("run <name>")
    .usage("<name> [args...]")
    .description("run a saved transform on piped input")
    .allowUnknownOption()
    .allowExcessArguments()
    .action(async (name, _opts, command) => {
      await cmdRun(name, transformArguments(command, 1));
    });

  program.command("list").description("list all saved transforms").action(cmdList);

  program.command("view <name>").description("print the source of a saved transform").action(cmdView);

  program.command("rm <name>").description("delete a saved transform").action(cmdRm);

  program
    .command("desc <name> [description]")
    .description("update the description of a saved transform")
    .action(cmdDesc);

  program
    .command("help [topic]")
    .description("show help for a command or a topic")
    .action(cmdHelp);

  for (const command of program.commands) {
    const text = COMMAND_HELP[command.name()];
    if (text) command.addHelpText("after", text);
  }
}

function cmdHelp(topic?: string): void {
  if (topic === undefined) return program.outputHelp();
  if (Object.hasOwn(TOPICS, topic)) {
    process.stdout.write(TOPICS[topic]);
    return;
  }
  const command = program.commands.find((c) => c.name() === topic);
  if (command) return command.outputHelp();
  throw new UsageError(
    `unknown help topic '${topic}' (topics: ${Object.keys(TOPICS).join(", ")}; or a command name)`,
  );
}

// Root options before a subcommand are an error. preAction lets `--help` through.
let firstRootOption: string | undefined;
for (const name of ["save", "desc", "force"]) {
  program.on(`option:${name}`, () => (firstRootOption ??= `--${name}`));
}
program.hook("preAction", (_program, actionCommand) => {
  if (actionCommand !== program && firstRootOption !== undefined) {
    throw new UsageError(
      `'${firstRootOption}' can't be used with the '${actionCommand.name()}' command`,
    );
  }
});

try {
  // Probe options before the first argument. With -f or -e, skip subcommands
  // so "rm" or "list" reach the transform. Pass-through is for the probe only.
  program.passThroughOptions().parseOptions(process.argv.slice(2));
  program.passThroughOptions(false);
  const opts = program.opts();
  if (opts.file === undefined && opts.expr === undefined) addSubcommands();
  await program.parseAsync();
} catch (err) {
  process.stderr.write(`error: ${(err as Error).message}\n`);
  if (err instanceof UsageError) process.stderr.write(`${USAGE_HINT}\n`);
  process.exit(1);
}
