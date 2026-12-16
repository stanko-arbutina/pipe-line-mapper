import { createInterface } from "node:readline";
import * as util from "./util/index.js";
import { parseArgs } from "./args.js";
import type { ParsedArgs, TransformFn } from "./types.js";

export { shellExec } from "./util/shellExec.js";
export type { ParsedArgs, TransformFn, Util } from "./types.js";

/**
 * Maps each stdin line through `transform` to stdout, in order. Resolves if
 * the reader closes early (EPIPE); never exits the process.
 */
export async function pipeLineMapper(
  transform: TransformFn,
  args?: ParsedArgs,
): Promise<void> {
  const resolvedArgs: ParsedArgs = args ?? parseArgs(process.argv.slice(2));
  const out = process.stdout;
  const rl = createInterface({ input: process.stdin, crlfDelay: Infinity });

  let streamError: NodeJS.ErrnoException | undefined;
  let wake: (() => void) | undefined;
  const onError = (err: NodeJS.ErrnoException) => {
    streamError ??= err;
    rl.close();
    wake?.();
  };
  out.on("error", onError);

  try {
    let index = 0;
    for await (const line of rl) {
      if (streamError) break;

      let result: string | undefined;
      try {
        result = await transform(line, index, util, resolvedArgs);
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        throw new Error(`transform failed on line ${index + 1}: ${msg}`);
      }
      index++;
      if (result === undefined) continue;

      if (!out.write(`${result}\n`)) {
        await new Promise<void>((resolve) => {
          wake = resolve;
          out.once("drain", resolve);
        });
        wake = undefined;
      }
      if (streamError) break;
    }
  } finally {
    rl.close();
    out.off("error", onError);
  }

  if (streamError && streamError.code !== "EPIPE") throw streamError;
}
