// Returns undefined for lines containing "skip" (filtered out),
// otherwise uppercases the line.
export default (line) => {
  if (line.includes("skip")) return undefined;
  return line.toUpperCase();
};
