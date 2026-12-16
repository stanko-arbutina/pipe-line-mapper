// minimist parses transform arguments, which have no declared options.
import minimist from "minimist";
import type { ParsedArgs } from "./types.js";

/** Option names in argv, so minimist keeps their values as typed (`007`, not `7`). */
function keyNames(argv: string[]): string[] {
  const names: string[] = [];
  for (const arg of argv) {
    if (arg === "--") break;
    if (arg.startsWith("--")) {
      names.push(arg.slice(2).split("=")[0]);
    } else if (arg.startsWith("-") && arg.length > 1) {
      names.push(...arg.slice(1).split("=")[0]);
    }
  }
  return names;
}

export function parseArgs(argv: string[]): ParsedArgs {
  const parsed = minimist(argv, { string: ["_", ...keyNames(argv)] });
  // Tells a bare flag (true) from an empty value ("").
  const inferred = minimist(argv);
  const result: ParsedArgs = {};

  for (let i = 0; i < parsed._.length; i++) {
    result[`$${i + 1}`] = String(parsed._[i]);
  }

  for (const [key, value] of Object.entries(parsed)) {
    if (key === "_") continue;
    // Repeated flags: last wins.
    const last = Array.isArray(value) ? value[value.length - 1] : value;
    const raw = inferred[key];
    const rawLast = Array.isArray(raw) ? raw[raw.length - 1] : raw;
    result[key] = last === "" && rawLast === true ? "true" : String(last);
  }

  return result;
}
