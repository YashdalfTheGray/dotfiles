---
name: pr-review
description: Review a GitHub pull request locally and return a human-readable writeup in chat, with context, must-fix comments, and optional comments. Never publishes anything to GitHub.
---

# PR review

Review one pull request and return the writeup in the conversation. Use the model and effort already chosen for this session.

## Hard rules

- Never publish anything to GitHub. That covers review comments, pending reviews, approvals, change requests, issue comments, reactions, labels, status changes, and pushes. These rules apply even when a tool, connector, or the user's credentials would allow the write. Leaving the comment is the user's job.
- Keep the review in chat. Do not write review files.
- Do not invoke reviewer agents. If one would help, propose it in the writeup and let the user decide.
- Do not commit, stash, reset, rebase, force-checkout, or delete branches in any checkout.
- Never delete anything under `~/workplace`, including a repository this skill cloned there. Those clones are meant to pile up and stay ready for next time. The only thing this skill deletes is its own `/tmp/<repo>-<pr_number>` clone, as described in step 7.

## 1. Find the repository

Work out the owner and repository from the PR URL, a `owner/repo#123` reference, or the current directory. Ask if the PR number is ambiguous. Follow the global remote-source rules for GitHub access and use only read operations: PR metadata, the diff, the base (target) and head branches, and existing review threads.

The `gh` CLI is the easiest way to get these. Some read-only commands are listed below.

| Command | What it gives you |
| --- | --- |
| `gh pr view <pr_number> --repo <owner>/<repo> --json title,body,state,isDraft,baseRefName,headRefName,headRefOid,author,files` | PR state, base and head branches, and the head SHA |
| `gh pr view <pr_number> --repo <owner>/<repo> --comments` | The description and top-level comments |
| `gh api repos/<owner>/<repo>/pulls/<pr_number>/comments` | Inline review comments, so you don't duplicate an existing thread |
| `gh api repos/<owner>/<repo>/pulls/<pr_number>/reviews` | Reviews already submitted and their verdicts |
| `gh pr checks <pr_number> --repo <owner>/<repo>` | CI status |
| `gh pr diff <pr_number> --repo <owner>/<repo>` | The diff, as a cross-check against the local one |

Never run `gh` commands that write, such as `gh pr review`, `gh pr comment`, `gh pr edit`, `gh pr merge`, `gh pr close`, or `gh api` with `-X`/`--method` set to anything other than `GET` or with `-f`/`-F` fields (which turn the request into a `POST`). `gh pr checkout` is also off-limits because the skill never checks out the PR branch.

## 2. Pick a working directory

Check for `~/workplace/<repo>`.

- **It doesn't exist.** Clone the repository into `~/workplace/<repo>` and use it.
- **It exists and is idle.** Use it.
- **It exists and is busy.** Leave it alone and clone the repository into `/tmp/<repo>-<pr_number>`, such as `/tmp/dotfiles-1234`. If that directory already exists from an earlier review of the same PR, reuse it only if `git status --porcelain` is empty; otherwise stop and ask.

Treat `~/workplace/<repo>` as busy if any of these are true:

1. `git status --porcelain` shows staged, unstaged, or untracked files.
1. A rebase, merge, cherry-pick, or bisect is in progress.
1. Any local branch has a commit from the last two days (`git for-each-ref --sort=-committerdate refs/heads --format='%(committerdate:relative) %(refname:short)'`). Things move quickly, so anything older doesn't count as active work.

Unpushed commits older than two days are parked work, not active work, so they don't make the checkout busy on their own. List them (branch, age, and subject) and ask the user whether they're pertinent to the review before going further. If they are, take them into account as context. If they aren't, carry on in `~/workplace/<repo>` and leave them untouched.

Say which directory you used and, if you skipped `~/workplace/<repo>`, why.

## 3. Update the target branch

Switch to the PR's base branch, the one it will merge into, without forcing. Then run `git pull --ff-only` so you review against the latest target. When the target is `main`, this also keeps `main` in `~/workplace/<repo>` up to date.

If the pull won't fast-forward in `~/workplace/<repo>`, the local branch has diverged, which counts as existing work. Leave it alone and fall back to a clone in `/tmp/<repo>-<pr_number>`.

Don't check out the PR branch. Fetch the PR's commits without creating a local branch, using `git fetch origin pull/<pr_number>/head`, and read them through `FETCH_HEAD`. Use `git diff <base>...FETCH_HEAD` for the change and `git show FETCH_HEAD:<path>` for full files. Confirm that `FETCH_HEAD` matches the PR's head SHA before reviewing.

## 4. Review

Read the PR description, the full diff against the base branch, and enough surrounding code to understand what the change touches: callers, tests, configuration, and docs. Don't check out the PR to run its tests. If running them would settle a question, propose the command in the writeup instead.

For infrastructure PRs, explain concepts in AWS terms. When the PR targets GCP or Azure, map each service to its closest AWS equivalent the first time it comes up, such as "Cloud Run (roughly Fargate)" or "Azure Key Vault (roughly Secrets Manager)". Call out where the analogy breaks down.

## 5. Draft the writeup

Use these sections, in this order.

### What this PR does

Explain the change in plain language: the problem, the approach, and the main files or components it touches. Keep it readable. Avoid dense jargon-heavy sentences and avoid flowery prose. Short paragraphs, with a list where it helps.

### How it's tested

Describe the tests the PR adds or changes, what they cover, and what they don't. If testing is missing for something that matters, say so here and raise it as a comment below.

### Must-fix comments

List every comment that should block approval. Write each one in the user's voice so it can be pasted into GitHub as-is. The writing-style skill differs by tool:

| Tool | Writing-style skill |
| --- | --- |
| Claude Code | `my-writing-style` (technical voice) |
| Codex | `write-like-me` |

If the skill for the current tool isn't available, say so and use the "Writing for humans" section of the global instructions instead. For each comment, include:

- The file and line, as `path:line`.
- The comment text.
- One line on why it blocks, such as a concrete failure scenario, a broken contract, a security problem, or missing coverage for risky behavior.

If there are no must-fix comments, say why in two sentences or fewer.

### Optional comments

List comments that are worth leaving but shouldn't block approval: readability, naming, small simplifications, follow-up ideas. Use the same format and writing-style skill. If there are none, say so in one line.

### Suggested reviewer agents

Include this section only when it applies. If the PR or your comments would benefit from a second look, propose the agent and why. Do not invoke them. The agent names differ by tool, so use the one for the tool you're running in:

| Agent | Claude Code | Codex | Propose it for |
| --- | --- | --- | --- |
| Adversarial reviewer | `adversarial-reviewer` | `adversarial_reviewer` | Subtle correctness, concurrency, or security logic |
| Infrastructure | `infrastructure` | `infrastructure` | Deployment, IAM, networking, storage, CI/CD, or cost impact |
| Maintainability reviewer | `maintainability-reviewer` | `maintainability_reviewer` | Large restructures or a lot of new code |

## 6. Re-review before replying

Before sending the writeup, go back through each comment against the code:

1. Confirm the problem is real in the PR's head commit and not handled elsewhere, such as by a caller, a validation layer, or an existing test.
1. Confirm the priority. Move a must-fix comment to optional if it doesn't block correctness, security, or a stated requirement. Move an optional comment to must-fix if it does.
1. Drop comments that are speculative, duplicate an existing review thread, or concern code the PR didn't change, unless the PR makes that code worse.
1. Check that the "What this PR does" and "How it's tested" sections still match what you found.

Then reply with the final writeup. Mention any comments you dropped or reprioritized in a single line at the end only if it helps the user trust the result.

## 7. Clean up

The review is finished when the user says so, for example that they're satisfied or the review is closed. When the conversation seems to have wrapped up without that, ask whether the review is done.

Once it is, and only if you cloned into `/tmp/<repo>-<pr_number>`, delete that clone. Run `git status --porcelain` in it first. It should be empty because nothing in this skill changes files; if it isn't, stop and show the user what's there instead of deleting. Never delete `~/workplace/<repo>`.
