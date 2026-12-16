// args.$1 is the first positional argument, args.label comes from --label=api
export default (line, index, util, args) => `${args.$1} - ${args.label} - ${line}`;
