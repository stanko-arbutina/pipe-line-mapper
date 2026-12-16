import { join } from "node:path";
import {
  readFileSync,
  writeFileSync,
  mkdirSync,
  existsSync,
  unlinkSync,
  readdirSync,
} from "node:fs";
import type { RegistryEntry } from "./types.js";
import { REGISTRY_DIR, RE } from "./constants.js";
import { UsageError } from "./errors.js";

function ensureDir(): void {
  if (!existsSync(REGISTRY_DIR)) {
    mkdirSync(REGISTRY_DIR, { recursive: true });
  }
}

export function assertValidName(name: string): void {
  if (!RE.transformName.test(name)) {
    throw new UsageError(
      `invalid transform name "${name}": must match ${RE.transformName.source} (letters, digits, "_" and "-", not starting with "-")`,
    );
  }
}

function transformPath(name: string): string {
  assertValidName(name);
  return join(REGISTRY_DIR, `${name}.js`);
}

export function extractDescription(source: string): string | null {
  source = source.replace(RE.shebang, "");
  const lineMatch = source.match(RE.lineComment);
  if (lineMatch) return lineMatch[1].trim() || null;

  const blockMatch = source.match(RE.blockComment);
  if (blockMatch) {
    return (
      blockMatch[1]
        .split("\n")
        .map((l) => l.replace(RE.blockStar, "").trim())
        .filter(Boolean)
        .join(" ") || null
    );
  }

  return null;
}

/** Replaces the top comment with `// description`, or removes it if blank. Keeps a shebang first. */
export function withDescription(source: string, description: string | null): string {
  const shebang = source.match(RE.shebang)?.[0] ?? "";
  source = source.slice(shebang.length);
  source = source.replace(RE.leadingLineComments, "");
  source = source.replace(RE.leadingBlockComment, "");
  const text = description?.trim().replace(/[\r\n\u2028\u2029]+/g, " ");
  return shebang + (text ? `// ${text}\n${source}` : source);
}

export function setDescription(name: string, description: string | null): void {
  const filePath = transformPath(name);
  if (!existsSync(filePath)) {
    throw new Error(`transform "${name}" not found`);
  }

  const source = readFileSync(filePath, "utf-8");
  writeFileSync(filePath, withDescription(source, description), "utf-8");
}

export function saveTransform(
  name: string,
  content: string,
  force: boolean,
): RegistryEntry {
  const filePath = transformPath(name);
  ensureDir();

  if (existsSync(filePath) && !force) {
    throw new Error(
      `transform "${name}" already exists (use --force to overwrite)`,
    );
  }

  writeFileSync(filePath, content, "utf-8");

  return { name, file: filePath, description: extractDescription(content) };
}

export function loadTransform(name: string): RegistryEntry {
  const filePath = transformPath(name);
  if (!existsSync(filePath)) {
    throw new Error(`transform "${name}" not found`);
  }
  const source = readFileSync(filePath, "utf-8");
  return { name, file: filePath, description: extractDescription(source) };
}

export function listTransforms(): RegistryEntry[] {
  if (!existsSync(REGISTRY_DIR)) return [];
  const entries: RegistryEntry[] = [];

  for (const file of readdirSync(REGISTRY_DIR)) {
    if (!file.endsWith(".js")) continue;
    const name = file.replace(RE.jsExt, "");
    const filePath = join(REGISTRY_DIR, file);
    const source = readFileSync(filePath, "utf-8");
    entries.push({
      name,
      file: filePath,
      description: extractDescription(source),
    });
  }

  return entries.sort((a, b) => a.name.localeCompare(b.name));
}

export function deleteTransform(name: string): void {
  const filePath = transformPath(name);
  if (!existsSync(filePath)) {
    throw new Error(`transform "${name}" not found`);
  }
  unlinkSync(filePath);
}
