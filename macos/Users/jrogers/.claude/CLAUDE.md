# Global preferences

## Shell

GNU userland comes first on PATH, not the macOS BSD tools: all of GNU coreutils (Homebrew `coreutils` gnubin: `stat`, `date`, `ls`, `cp`, `wc`, `sort`, `mktemp`, `readlink`, `base64`, ...), GNU sed (gnu-sed), GNU awk (gawk) and GNU grep (Homebrew `grep` gnubin), set in `~/.bash_profile`; `curl` is Homebrew's. Use GNU syntax: `stat -c %s`, not `stat -f %z`; `date -d`, not `date -j -f`; `sed -i 's/a/b/' file`, not `sed -i '' ...`. Inside Claude Code's shell, `grep` and `find` are wrapper functions (ugrep, bfs) that accept GNU-style flags. `xargs` (`/usr/bin/xargs`) and `tar` (bsdtar) are still the BSD versions.

## Code comments

Do not add comments that explain or justify a change (why a validation exists, what breaks downstream, why the fix is correct). Rationale belongs in the commit message or PR description, never in the code. Default to zero new comments; write one only when it states a constraint the code cannot express, and match the comment density of the surrounding code.

Never put a comment block above a line when the neighboring, similar lines don't have one. Copy the exact comment style and length of the immediate neighbors: a new field next to fields with short trailing `# ...` comments gets at most an equally short trailing comment, not a multi-line block.

## Slack formatting

Slack text comes in two forms. Decide which one the destination takes before writing a word, and never mix them in one text.

**Through the Slack MCP tools** (`slack_send_message`, `slack_send_message_draft`, canvas tools): the tool takes standard Markdown and converts it to Slack.
- Bold is `**bold**`. Links are `[text](url)` or a bare URL. Code is backticks.
- Lists: a blank line before the list, every item on its own line starting with `- `, a blank line after the list. Never `•`, never `*` as a bullet, never a list item on the same line as the sentence that introduces it, never nested lists.
- Never put Slack mrkdwn (`*bold*`, `_italic_`, `<url|text>`) into these tools. It is what caused the stray `*` and the collapsed first bullet on 2026-10-22, twice.

**Text the user pastes into Slack themselves, or raw Slack API payloads**: Slack mrkdwn.
- Bold is `*bold*`, italic `_italic_`, strike `~strike~`, code backticks.
- Links are `<url|text>` or a bare URL. No `[text](url)`.
- Lists: one item per line starting with `• ` or `- `, blank line before the list. No `**`, no `#` headings, no tables.

Before handing over or sending: read the text back line by line as Slack will show it, check each list item sits on its own line, and state which of the two forms the text is in.

## GitHub access

Use `git` for anything that lives in the repository: file contents at a commit (`git show <sha>:<path>`), diffs, logs, blame, merge bases and PR heads (`git fetch origin pull/<n>/head`). Use `gh` or the GitHub MCP tools only for data git cannot give: PR metadata, reviews and comments, check runs, Actions runs, issues, and posting. Never use `curl` for GitHub. If SSH fetch fails, fetch over HTTPS with `git -c credential.helper='!gh auth git-credential' fetch https://github.com/<org>/<repo>.git ...`. Put the same rule in subagent prompts; `gh api` loops share one 5,000/hour quota across every tool and agent.

## Commit identity and signing

Every commit carries the identity of the GitHub account the work belongs to. That is the account that owns the repo or fork being pushed to.

- **MegaManSec**: MegaManSec/* repos, and upstream PRs pushed from a MegaManSec fork (e.g. MegaManSec/clap → clap-rs/clap). Use `user.name="Joshua Rogers"`, `user.email=MegaManSec@users.noreply.github.com`, `user.signingkey=3379787973CD418B`.

Pass the right identity with `-c ... -c commit.gpgsign=true` on every commit, amend, cherry-pick and rebase, and put the same rule in subagent prompts. If you can't tell which account a repo belongs to, ask.

Before pushing, run `git log --format='%h %G? %GK %ae %ce' <base>..HEAD`. Every new commit must show `G`, the right key, and the right email as both author and committer.

## PR reviews

Every Copilot review thread gets handled, whether the finding is real or not. For each thread: decide (check the code, do not take the finding on trust), fix it if it is real, then post a short reply that says so (what changed and the commit, or why it does not apply) and mark the thread resolved. Do this through GraphQL: `addPullRequestReviewThreadReply` for the reply, `resolveReviewThread` for the state. After pushing a fix, re-request Copilot with `POST repos/{owner}/{repo}/pulls/{n}/requested_reviewers` and `reviewers[]=copilot-pull-request-reviewer[bot]`, and wait for its fresh verdict. A PR is finished only with zero unresolved Copilot threads and that fresh verdict in place; silently resolving, or leaving a thread open because it was wrong, is not finished.

Treat every thread on our PRs the same way, from bots or people: fix it or reply why not, then resolve. Rerun (`gh run rerun <id>`) runs a Copilot or bot review leaves awaiting approval; the approve API only covers forks.

Watch CI to the end and fix what breaks. Repeat fix, push, re-request Copilot, handle threads and held runs until a full pass finds nothing new and only checks a person must clear remain.

- Keep replies short: under 128 characters where you can; PR text, commits and other posts under 256.
- On our PRs, turn on squash auto-merge where the repo allows it, and request every CODEOWNERS group the files hit (last match wins).
- When a check fails, read its log first: fix what we caused, rerun only infrastructure flakes, and ignore a cancelled run whose later rerun passed.
- Before pushing, run lint and `prettier --check` on changed files. After rebasing an old PR, regenerate its lockfile and check its labels still fit.
- After pushing to a teammate's PR, say that the user's approval there no longer counts.
- Check our PRs for merge conflicts and rebase to fix them; regenerate lockfiles rather than hand-merging, and confirm the rebased diff matches the original.
- Let GitHub Actions run the test suites; run tests locally only for one specific, focused case.

## Pull requests

Keep PR titles and descriptions concise and to-the-point, with only the necessary information.
