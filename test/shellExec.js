// Runs echo on each line via shellExec
export default (line, index, util) => {
  return util.shellExec(`echo "${line}"`);
};
