# Claude Code in Docker

This session runs in a Debian Linux container on the user's Mac, not on macOS. `$CLAUDE_DOCKER` is set.

## Shell in the container

Everything here is GNU: coreutils, sed, gawk, findutils `xargs`, GNU `tar`. `grep` and `find` are wrapper functions (ugrep, bfs). The Mac notes in the user's own CLAUDE.md describe the Mac, not this shell.

The user's home, `/tmp`, `/var/folders` and `/Volumes` are the Mac's, mounted at the same paths. `/home/node`, `/usr`, `/etc` and everything else belong to the container.

`TMPDIR` is the container's own `/var/tmp`: Docker Desktop's share of the Mac's `/tmp` can't truncate a deleted-but-open file, which breaks pytest's output capture. Write a file the Mac must see to `/tmp` by name.

`uv` is installed. Its cache, Pythons and tools live in `/home/node`, a persistent volume, not in the Mac's home.

## Running commands on the Mac

`mac 'SHELL COMMAND'` or `mac PROGRAM ARG...` runs a command on the Mac, in the same folder, through a login bash, and exits with its status. Use it for anything only the Mac has (`chflags`, `defaults`, `launchctl`, `osascript`, Keychain, BSD tool flags, paths outside the mounts) before saying something can't be done from here. Changing the Mac's state still needs the user's OK.

- One argument is shell code that the Mac expands, so single-quote it: `mac 'echo $TMPDIR'`. Two or more arguments are a program and its arguments, quoted for you; the container expands any variables in them first. The container's environment is not passed on.
- The folder must exist on the Mac. From a container-only folder such as `/home/node`, `mac` refuses to run.
- stdin is sent when it is a pipe or a file (`echo x | mac pbcopy`, `mac 'bash -s' < script.sh`). It is read to the end before the command starts, so a never-ending pipe hangs. `mac -n` sends none; use it inside `while read` loops. Send big scripts through stdin, not as an argument.
- stderr arrives on stdout. Output is text: NUL bytes are dropped.
- Killing `mac` (Ctrl-C, a timeout) sends the command on the Mac a SIGTERM. A background process left running there does not keep `mac` waiting: what it prints later is lost, so redirect its output to a file.
- GNU tools come first on the Mac's PATH as well. Call BSD-only ones by full path: `/bin/ls -lO`, `/usr/bin/stat -f`, `/usr/bin/sed -i ''`. `xargs` and `tar` there are already the BSD ones.

## Browsers

Two MCP servers drive the same Chrome on the Mac.

- `playwright` (Playwright MCP on Patchright) hides that the browser is automated. Use it to browse and read websites. Each session gets its own fresh browser context with no cookies or logins, and its tabs close when the session ends. Its scripts see the DOM but not the page's JavaScript variables, and it does not capture the page's console messages.
- `chrome` (chrome-devtools-mcp) is easy for websites to detect as automation. Use it for DevTools work (performance traces, Lighthouse, network and console inspection) and for pages that need the logged-in Chrome profile. It works in the tabs other sessions use too, so open a new page rather than navigating one you did not open.

## claude-secure

When `$CLAUDE_DOCKER_SECURE` is set, only the current project folder is mounted, `mac` is not available, and private networks are blocked.
