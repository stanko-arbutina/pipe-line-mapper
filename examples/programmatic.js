import { pipeLineMapper } from "@stanko-arbutina/pipe-line-mapper";

pipeLineMapper((line, index, util, args) => {
  // args.$1 → first positional, args.label → --label=api
  return `${args.$1} - ${args.label} - ${line.toUpperCase()}`;
});
