#!/bin/sh
# scripts/check-full.sh: every check, scripts/check-fast.sh then the slower suites. tutti runs it once at
# the end of a run.
# tutti init wrote it; it is the project's to edit. Each suite is one command, run from the
# repository's root, and finds its own test files: a new test in an existing suite needs no edit here.
# Each runs in a subshell, ( ), so that a command failing anywhere in it (cd web && npm test) fails
# the script, and its cd leaves the next suite at the root.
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

# lock NAME: take turns on suite NAME with the checks running at once in this repository's other
# worktrees, until unlock or the end of the script. The lock is a directory in the temp directory,
# named for the repository and the suite, holding its holder's PID; it is taken over once that
# process is gone. (macOS has no flock.)
lock() {
	lock_try="${TMPDIR:-/tmp}/check-$(repo_id)-$1.lock"
	until mkdir "$lock_try" 2>/dev/null; do
		lock_holder=$(cat "$lock_try/pid" 2>/dev/null) || lock_holder=
		if stale "$lock_try" "$lock_holder" && mkdir "$lock_try.take" 2>/dev/null; then
			# Only a taker holding .take removes another's lock: check it is still the stale one.
			if stale "$lock_try" "$lock_holder" && [ "$(cat "$lock_try/pid" 2>/dev/null)" = "$lock_holder" ]; then
				rm -rf "$lock_try"
			fi
			rmdir "$lock_try.take"
		else
			find "$lock_try.take" -prune -mmin +1 -exec rm -rf {} + 2>/dev/null || true # its taker died
			sleep 1
		fi
	done
	lock_dir=$lock_try
	echo $$ >"$lock_dir/pid"
}

unlock() {
	if [ -n "${lock_dir:-}" ]; then
		rm -rf "$lock_dir"
		lock_dir=
	fi
}

# stale DIR PID: the lock's holder is gone, or never wrote its PID in a minute.
stale() {
	if [ -n "$2" ]; then
		! kill -0 "$2" 2>/dev/null
	else
		[ -n "$(find "$1" -prune -mmin +1 2>/dev/null)" ]
	fi
}

# repo_id names the repository the same in all its worktrees: a checksum of its git directory.
repo_id() {
	(cd "$(git rev-parse --git-common-dir 2>/dev/null || echo .)" && pwd -P) | cksum | cut -d ' ' -f 1
}

trap unlock EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# from the merge check
printf '%s\n' 'SUITE: scripts/check-fast.sh'
(
scripts/check-fast.sh
)

# iOS Simulator tests and example app build, from scripts/ci-local.sh:50, one worktree at a time
printf '%s\n' 'SUITE: iOS Simulator tests and example app build'
lock ios-simulator-tests-and-example-app-buil
(
scripts/ci-local.sh ios
)
unlock

# Mac Catalyst tests, from scripts/ci-local.sh:56
printf '%s\n' 'SUITE: Mac Catalyst tests'
(
scripts/ci-local.sh catalyst
)

# library evolution build, from scripts/ci-local.sh:62
printf '%s\n' 'SUITE: library evolution build'
(
scripts/ci-local.sh evolution
)

# Linux swift build and test, from scripts/ci-local.sh:68
printf '%s\n' 'SUITE: Linux swift build and test'
(
scripts/ci-local.sh spm-linux
)
