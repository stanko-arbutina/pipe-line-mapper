import { homedir } from "node:os";
import { join } from "node:path";

export const REGISTRY_DIR = join(homedir(), ".pipe-line-mapper");

export const RE = {
  /** Matches a shebang and its line ending at the start of a transform. */
  shebang: /^#![^\r\n\u2028\u2029]*(?:\r\n|[\r\n\u2028\u2029]|$)/,
  /** Extracts the description from a leading `// comment` line. */
  lineComment: /^\s*\/\/\s*(.+)/,
  /** Extracts the description from a leading `/* block *\/` comment. */
  blockComment: /^\s*\/\*\s*([\s\S]*?)\s*\*\//,
  /** Strips the `* ` prefix from each line inside a block comment. */
  blockStar: /^\s*\*\s?/,
  /** Matches consecutive leading `//` lines for removal. */
  leadingLineComments: /^(\s*\/\/[^\n]*\n)+/,
  /** Matches a leading `/* block *\/` for removal. */
  leadingBlockComment: /^\s*\/\*[\s\S]*?\*\/\s*/,
  /** Saved-transform names: stay in the registry, can't look like an option. */
  transformName: /^[A-Za-z0-9_][A-Za-z0-9_-]*$/,
  jsExt: /\.js$/,
  /** File extensions accepted by `-f`. */
  transformFile: /\.m?js$/,
} as const;
