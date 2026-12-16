# Renders demo/demo.gif. Run from the repository root:
#   vhs demo/demo.tape
#
# The demo builds the CLI, points HOME at a temp directory, and uses a
# made-up log file, so your real saved transforms are never touched.

Output demo/demo.gif

Require node
Require npm

Set Shell "bash"
Set FontSize 18
Set Width 1440
Set Height 540
Set Padding 24
Set Theme "Catppuccin Mocha"
Set TypingSpeed 40ms

Hide
Type `export DEMO_DIR=$(mktemp -d) && npm run build --silent && alias pipe-line-mapper="node $PWD/dist/cli.js" && export HOME=$DEMO_DIR`
Enter
Type "cd $DEMO_DIR && printf '%s\n' '09:14:02 INFO  server started on :8080' '09:14:05 INFO  GET /health 200' '09:14:09 WARN  slow query took 1.2s' '09:14:11 ERROR db connection reset' '09:14:12 INFO  GET /users 200' '09:14:15 ERROR timeout calling payments' > app.log"
Enter
Type "export PS1='\[\e[1;34m\]~/logs\[\e[0m\] $ ' && clear"
Enter
Sleep 1s
Show

# The input.
Type "cat app.log"
Sleep 300ms
Enter
Sleep 1.5s

# An inline transform: return undefined to drop a line.
Type `cat app.log | pipe-line-mapper -e 'l => l.includes("ERROR") ? l : undefined'`
Sleep 500ms
Enter
Sleep 2s

# lodash is passed in as a helper.
Type `cat app.log | pipe-line-mapper -e '(l, i, { _ }) => _.truncate(l, { length: 28 })'`
Sleep 500ms
Enter
Sleep 2.5s

Type "clear"
Enter

# Save a transform that takes an argument.
Type `pipe-line-mapper -e '(l, i, u, args) => l.includes(args.$1) ? l : undefined' --save=level --desc "Filter by level"`
Sleep 500ms
Enter
Sleep 1.5s

Type "pipe-line-mapper list"
Sleep 300ms
Enter
Sleep 1.5s

# Run it by name, passing the level.
Type "cat app.log | pipe-line-mapper run level WARN"
Sleep 300ms
Enter
Sleep 3s

Hide
Type "rm -rf $DEMO_DIR"
Enter
