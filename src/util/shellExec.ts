import { execSync } from "node:child_process";

export function shellExec(command: string): string {
  try {
    return execSync(command, {
      encoding: "utf8",
      timeout: 30_000,
      stdio: ["ignore", "pipe", "pipe"],
    }).trim();
  } catch (err: unknown) {
    // Prefer the child's output over the generic message.
    const e = (err ?? {}) as { stderr?: unknown; stdout?: unknown; message?: string };
    const msg = String(e.stderr ?? "").trim() || String(e.stdout ?? "").trim() || e.message || String(err);
    throw new Error(`shellExec failed: ${msg}`);
  }
}
