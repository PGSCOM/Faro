# Security policy

Faro can run an HTTP server on your local network and connect to MCP servers,
so security reports matter.

## Reporting a vulnerability

Please **don't open a public issue**. Report it privately through
[GitHub's vulnerability reporting](https://github.com/PGSCOM/Faro/security/advisories/new).

Include what an attacker can do, the steps to reproduce it, and the Faro
version and device. You'll get an answer within a week. Once a fix ships, the
advisory is published with credit to you, unless you'd rather stay anonymous.

## Scope

Especially interesting:

- Reaching the local server without the bearer token, or from outside the
  local network.
- Ways for an MCP server or a downloaded model to read data it shouldn't, or
  to act without the user's consent.
- Anything that sends conversation data off the device unexpectedly.

Only the latest release is supported.
