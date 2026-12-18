#!/bin/sh
# scripts/check-fast.sh: tutti's merge check, run on every ticket before it merges.
# tutti init wrote it; it is the project's to edit. Each suite is one command, run from the
# repository's root, and finds its own test files: a new test in an existing suite needs no edit here.
# Each runs in a subshell, ( ), so that a command failing anywhere in it (cd web && npm test) fails
# the script, and its cd leaves the next suite at the root.
# tutti --overnight's pre-flight runs it on the base's head with TUTTI_CHECK_WHOLE=1: a suite that
# checks only a branch's change since main checks the whole project then, as that change is empty.
# Each suite prints SUITE: <name> as it starts. A suite that reruns a failed test, and passes when
# the rerun does, prints FLAKY: <test> for it: the ticket merges, and tutti warns of it.
# Run by a worker of tutti's, which names a file in TUTTI_PROGRESS_FILE: the lines it prints that
# start SUITE: or PROGRESS: are copied there too, for the worker's card on tutti's dashboard.
if [ -n "${TUTTI_PROGRESS_FILE:-}" ] && [ -z "${TUTTI_PROGRESS_COPIED:-}" ]; then
	TUTTI_PROGRESS_COPIED=1
	export TUTTI_PROGRESS_COPIED
	exec 3>&1
	progress_status=$({ {
		sh "$0" "$@"
		echo $? >&4
	} | awk -v file="$TUTTI_PROGRESS_FILE" '{ print; fflush() } /^[ \t]*(SUITE|PROGRESS):/ { print >>file; fflush(file) }' >&3; } 4>&1)
	exit "$progress_status"
fi
set -e
cd "$(dirname "$0")/.."

# swift-format lint, from scripts/ci-local.sh:40
printf '%s\n' 'SUITE: swift-format lint'
(
scripts/ci-local.sh lint
)

# macOS host build, tests and AppKit example app, from scripts/ci-local.sh:44
printf '%s\n' 'SUITE: macOS host build, tests and AppKit example app'
(
scripts/ci-local.sh spm-macos
)
