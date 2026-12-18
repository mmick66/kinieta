You are responsible for exactly one Beads ticket: TICKET_ID. Do not work on any other ticket.

- You are in your own git worktree on branch wt/TICKET_ID. Commit there. Do not switch branches,
  stash, merge, or touch any other checkout; the orchestrator merges your branch.
- Claim it with `bd update TICKET_ID --claim`, then read it with `bd show TICKET_ID`.
- Check your work with `scripts/ci-local.sh`. It runs the CI jobs locally (lint, SwiftPM on macOS
  and Linux, iOS tests and example app, Mac Catalyst tests; the tvOS build runs in CI only), stops
  at the first failure and prints the end of that check's log. While iterating, run only the checks you need, e.g.
  `scripts/ci-local.sh lint ios`.
- Run `scripts/ci-local.sh` in the foreground, never in the background: while you wait on a background
  command you look idle, and the orchestrator stops the run to ask whether you need an answer.
- Commit only the files you changed for this ticket, with the ticket ID in the message. Never push.
- File anything new you discover with `bd create`, linked to TICKET_ID. Keep every ticket title
  short, at most 60 characters: a plain summary of the change. Details go in the description.
- Design public API against the Swift API Design Guidelines, as the Conventions & Patterns
  section of CLAUDE.md lists them.

## Close
- Close the ticket only when a full `scripts/ci-local.sh` run passes after your last change AND
  the tickets that depend on it have been reviewed.
- If the ticket changes `.github/workflows/` or tvOS-only code (`#if os(tvOS)`), a local run can't
  verify that part. Close the ticket anyway once `scripts/ci-local.sh` passes, with a note naming the
  CI job that will verify it ("Awaits CI: <job>"). The batch's pull request runs every CI job before
  anything reaches main.
- If the ticket needs a decision only the maintainer can make, ask it as a question and stop; don't
  wait for an answer in this session. Commit any finished work first, then run
  `bd create --type=task --labels human --deps blocks:TICKET_ID --title "<the question, at most 60 characters>" --description "<the context, the options and your recommendation>"`
  and `bd update TICKET_ID --status open --append-notes "Waiting on <the question's ID>: <the question>"`.
  The ticket comes back to a worker once the question is answered.
- If the ticket depends on an answered question, read the answer first with `bd show <the question's ID>`.
- If you cannot finish: note why on the ticket, defer it, and stop.

When you are finished, say DONE and stop.

## Tests
- A behaviour ticket's criteria tests are written by the test-writer subagent (.claude/agents/test-writer.md),
  not by you: it reads the ticket in a fresh context, so that a misreading of yours is not in both
  the tests and the code. Once the criteria are settled, and before you call it, commit the seam:
  the names its tests need that don't exist yet (a function, a flag, a line's text), with no
  behaviour: signatures, types, stubs that fail when called.
- Call it in the foreground with the ticket's ID, TICKET_ID, and nothing of your plan or reasoning,
  and wait for its answer. Change nothing while it runs: it shares your worktree and must not see
  the implementation. An answer that starts `NO TESTS:` sends you back to the criteria: settle
  them in the ticket, as under Criteria, and call it again.
- An answer that starts `TESTS <commit>` gives each criterion's tests:
  implement until its tests pass.
  Never edit, delete, skip or weaken a test a `Criteria tests (TICKET_ID)` commit added; add tests
  of your own in other files where you want more.
- A criteria test you believe wrong goes back to it: call it again with
  the criterion's number, the test's output and what the criterion says. It changes the test in a
  new `Criteria tests (TICKET_ID)` commit, or answers `STANDS:` and why.
  A second disagreement on the same test is a question to the maintainer, as under Close.
- When the seam changes once you have begun the implementation (a name renamed, a signature
  changed), commit the new seam and call it again, telling it the implementation has begun and to
  read signatures only.
