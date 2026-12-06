// party-maintainer: one CLI, one subcommand per part of the Agent SDK steps.
// Run it from the starter directory; Node 24 runs the TypeScript directly.
//
//   node ~/demos/agent-sdk/src/index.ts hello            query() instead of claude -p
//   node ~/demos/agent-sdk/src/index.ts tests            custom tool, typed output
//   node ~/demos/agent-sdk/src/index.ts fix "<finding>"  hook, human gate, rewind
import { fix } from "./fix.ts";
import { hello } from "./hello.ts";
import { tests } from "./tests.ts";

const [command, ...rest] = process.argv.slice(2);

switch (command) {
  case "hello":
    await hello();
    break;
  case "tests":
    await tests();
    break;
  case "fix":
    await fix(rest.join(" "));
    break;
  default:
    console.error(
      'Usage: node ~/demos/agent-sdk/src/index.ts <hello|tests|fix "<finding>">',
    );
    process.exit(2);
}
