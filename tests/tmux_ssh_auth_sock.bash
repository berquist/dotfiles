#!/usr/bin/env bash

# Check that functions.bash replaces a stale SSH_AUTH_SOCK inside of tmux, in
# both bash and zsh.  This uses a private tmux server, not your own.

set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp --directory)"
server="${tmp}/tmux"
failures=0

# Stop the private tmux server and remove the temporary files.
cleanup() {
    tmux -S "${server}" kill-server 2> /dev/null || true
    rm --recursive --force "${tmp}"
}
trap cleanup EXIT

# Source functions.bash in the shell $1 with TMUX=$2 and SSH_AUTH_SOCK=$3, run
# the hooks that it registered, and print the resulting SSH_AUTH_SOCK.
run_hooks() {
    local run
    # These expand in the child shell.
    # shellcheck disable=SC2016
    case "$1" in
        bash) run='for hook in "${PROMPT_COMMAND[@]}"; do eval "${hook}"; done' ;;
        zsh) run='for hook in "${preexec_functions[@]}"; do "${hook}"; done' ;;
    esac
    env --unset=PROMPT_COMMAND TMUX="$2" SSH_AUTH_SOCK="$3" "$1" -c "
        source '${repo}/functions.bash'
        ${run}
        printf '%s' \"\${SSH_AUTH_SOCK}\""
}

# Compare the actual value $3 to the expected value $2 for the test named $1.
check() {
    if [[ "$3" == "$2" ]]; then
        echo "ok: $1"
    else
        echo "FAIL: $1: expected '$2', got '$3'"
        failures=$((failures + 1))
    fi
}

tmux -S "${server}" -f /dev/null new-session -d
inside="${server},$(tmux -S "${server}" display-message -p '#{pid}'),0"

# Any live socket can stand in for an agent, so link to that of the server.
fresh="${tmp}/fresh"
other="${tmp}/other"
stale="${tmp}/stale"
ln --symbolic "${server}" "${fresh}"
ln --symbolic "${server}" "${other}"

for shell in bash zsh; do
    if ! command -v "${shell}" > /dev/null; then
        echo "skip: ${shell} is not installed"
        continue
    fi
    tmux -S "${server}" set-environment SSH_AUTH_SOCK "${fresh}"
    check "${shell}: stale socket is replaced" \
        "${fresh}" "$(run_hooks "${shell}" "${inside}" "${stale}")"
    check "${shell}: live socket is kept" \
        "${other}" "$(run_hooks "${shell}" "${inside}" "${other}")"
    check "${shell}: nothing changes outside of tmux" \
        "${stale}" "$(run_hooks "${shell}" "" "${stale}")"
    tmux -S "${server}" set-environment -r SSH_AUTH_SOCK
    check "${shell}: nothing changes when tmux has no socket" \
        "${stale}" "$(run_hooks "${shell}" "${inside}" "${stale}")"
done

[[ "${failures}" -eq 0 ]]
