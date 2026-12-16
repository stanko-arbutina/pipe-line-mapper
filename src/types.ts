import type * as util from "./util/index.js";

export interface ParsedArgs {
  [key: string]: string;
}

export type Util = typeof util;

/**
 * Gets each stdin line, its zero-based index, helpers and parsed arguments.
 * Return a string to print, or `undefined` to skip the line. May be async.
 */
export type TransformFn = (
  line: string,
  index: number,
  util: Util,
  args: ParsedArgs,
) => string | undefined | Promise<string | undefined>;

export interface RegistryEntry {
  name: string;
  file: string;
  description: string | null;
}

export interface RunOrSaveOpts {
  file?: string;
  expr?: string;
  save?: string;
  desc?: string;
  force?: boolean;
}
