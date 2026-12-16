#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONSUMER_DIR="$(mktemp -d)"
trap 'rm -rf "$CONSUMER_DIR"' EXIT

# Install outside the checkout so its development declarations cannot hide a
# missing published dependency. npm test has already built the package.
cd "$PROJECT_DIR"
# npm 10 (Node 22) runs `prepare` despite --ignore-scripts and prints its
# output to stdout; the tarball name is always the last line.
archive="$(npm pack --ignore-scripts --pack-destination "$CONSUMER_DIR" --loglevel=error | tail -n 1)"
cd "$CONSUMER_DIR"
printf '%s\n' '{"private":true,"type":"module"}' > package.json
npm install --ignore-scripts --no-audit --no-fund --package-lock=false --loglevel=error "./$archive"
cat > consumer.ts <<'TS'
import { pipeLineMapper, type TransformFn } from '@stanko-arbutina/pipe-line-mapper';

const transform: TransformFn = (line, index, { _ }) => {
  const result: string = _.capitalize(line);
  // An untyped lodash export would silently accept this and make the directive fail.
  // @ts-expect-error capitalize returns a string, not a number
  const invalid: number = _.capitalize(line);
  return result;
};
await pipeLineMapper(transform);
TS
# Reuse only the compiler executable; type resolution starts in this consumer.
"$PROJECT_DIR/node_modules/.bin/tsc" --strict --skipLibCheck false --module nodenext --moduleResolution nodenext consumer.ts
actual="$(printf 'hello\n' | node consumer.js)"
test "$actual" = Hello
actual="$(printf 'hello\n' | node_modules/.bin/pipe-line-mapper -e 'line => line.toUpperCase()')"
test "$actual" = HELLO
printf '%s\n' 'PASS: installed package types, lodash inference, public API, and CLI'
