import { resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { createInterface } from "node:readline";
import { readFileSync, existsSync } from "node:fs";
import { parseArgs } from "./args.js";
import { pipeLineMapper } from "./index.js";
import type { TransformFn, RunOrSaveOpts } from "./types.js";
import {
  assertValidName,
  saveTransform,
  withDescription,
  loadTransform,
  listTransforms,
  deleteTransform,
  setDescription,
} from "./registry.js";
import { NEW_TRANSFORM_TEMPLATE } from "./template.js";
import { UsageError } from "./errors.js";
import { RE } from "./constants.js";

export async function runOrSave(
  opts: RunOrSaveOpts,
  passthrough: string[],
): Promise<void> {
  if (!opts.file && !opts.expr) {
    throw new UsageError("required option '-f, --file <path>' or '-e, --expr <code>'");
  }
  if (opts.file && opts.expr) {
    throw new UsageError("'-f' and '-e' are mutually exclusive — use one or the other");
  }

  if (opts.save !== undefined) {
    doSave(opts, opts.save);
    return;
  }

  if (opts.desc !== undefined) throw new UsageError("'--desc' requires '--save'");
  if (opts.force) throw new UsageError("'--force' requires '--save'");

  return doRun(opts, passthrough);
}

export function cmdNew(): void {
  process.stdout.write(NEW_TRANSFORM_TEMPLATE);
}

export async function cmdRun(
  name: string,
  passthrough: string[],
): Promise<void> {
  const entry = loadTransform(name);
  const transform = await importTransform(entry.file, `saved transform "${name}"`);

  const parsedArgs = parseArgs(passthrough);
  await pipeLineMapper(transform, parsedArgs);
}

export function cmdList(): void {
  const entries = listTransforms();
  if (entries.length === 0) {
    process.stdout.write("No saved transforms.\n");
    return;
  }

  const nameWidth = Math.max(...entries.map((e) => e.name.length), 4);

  process.stdout.write(
    `${"Name".padEnd(nameWidth)}  Description\n`,
  );
  process.stdout.write(`${"-".repeat(nameWidth)}  ${"-".repeat(20)}\n`);

  for (const entry of entries) {
    const desc = entry.description ?? "(no description)";
    process.stdout.write(
      `${entry.name.padEnd(nameWidth)}  ${desc}\n`,
    );
  }
}

export function cmdView(name: string): void {
  const entry = loadTransform(name);
  process.stdout.write(readFileSync(entry.file, "utf-8"));
}

export function cmdRm(name: string): void {
  deleteTransform(name);
  process.stderr.write(`Deleted "${name}".\n`);
}

export async function cmdDesc(
  name: string,
  description?: string,
): Promise<void> {
  loadTransform(name); // fail before prompting
  let desc: string | null;

  if (description !== undefined) {
    desc = description;
  } else if (process.stdin.isTTY) {
    desc = await promptDescription();
  } else {
    throw new UsageError("a description is required when stdin is not a terminal");
  }

  setDescription(name, desc);
  process.stderr.write(`Updated description for "${name}".\n`);
}

function doSave(opts: RunOrSaveOpts, name: string): void {
  assertValidName(name);
  // Not -f: checking a file means running it.
  if (opts.expr !== undefined) compileExpr(opts.expr);
  let content = opts.file
    ? readFileSync(resolveTransformFile(opts.file), "utf-8")
    : `export default (\n${opts.expr}\n);\n`;

  if (opts.desc !== undefined) {
    content = withDescription(content, opts.desc);
  }

  const entry = saveTransform(name, content, opts.force ?? false);
  process.stderr.write(`Saved as "${entry.name}".\n`);
  process.stderr.write(`Run with: pipe-line-mapper run ${entry.name}\n`);
}

async function doRun(
  opts: RunOrSaveOpts,
  passthrough: string[],
): Promise<void> {
  let transform: TransformFn;

  if (opts.file) {
    transform = await importTransform(resolveTransformFile(opts.file), `file "${opts.file}"`);
  } else {
    transform = createExprTransform(opts.expr!);
  }

  const parsedArgs = parseArgs(passthrough);
  await pipeLineMapper(transform, parsedArgs);
}

async function importTransform(path: string, label: string): Promise<TransformFn> {
  const mod = await import(pathToFileURL(path).href);
  const transform = mod.transform ?? mod.default;
  if (typeof transform !== "function") {
    throw new Error(`${label} must export a 'transform' named function or a default function`);
  }
  return transform;
}

function resolveTransformFile(file: string): string {
  if (!RE.transformFile.test(file)) {
    throw new Error(`only .js and .mjs files are supported, got "${file}"`);
  }
  const resolvedPath = resolve(process.cwd(), file);
  if (!existsSync(resolvedPath)) {
    throw new Error(`file not found: "${file}"`);
  }
  return resolvedPath;
}

/** Compiles only; runs no user code. */
function compileExpr(expr: string): () => unknown {
  try {
    return new Function(`return (\n${expr}\n)`) as () => unknown;
  } catch (err) {
    throw new Error(`invalid inline expression: ${(err as Error).message}`);
  }
}

function createExprTransform(expr: string): TransformFn {
  const transform = compileExpr(expr)();
  if (typeof transform !== "function") {
    throw new Error("inline expression must evaluate to a function");
  }
  return transform as TransformFn;
}

async function promptDescription(): Promise<string | null> {
  const rl = createInterface({ input: process.stdin, output: process.stderr });
  const line = await new Promise<string>((resolve) => {
    rl.question("Description (optional, Enter to skip): ", (answer) => {
      rl.close();
      resolve(answer);
    });
  });
  return line.trim() || null;
}
