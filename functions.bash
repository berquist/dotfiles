#!/usr/bin/env bash

# Ensure the pager is used for certain Subversion operations.
svn() {
    if [[ "$1" == "diff" ]] || [[ "$1" == "log" ]] || [[ "$1" == "blame" ]]; then
        command svn "$@" | less
    else
        command svn "$@"
    fi
}

# Print all containers and images visible to buildah.
buildah_print() {
    buildah containers --all
    buildah images --all
}

# Prune everything related to buildah.
buildah_prune() {
    buildah containers --all
    buildah rm --all
    buildah containers --all
    buildah images --all
    buildah rmi --prune
    buildah rmi --all
    buildah images --all
}

# Prune everything related to Docker.
docker_prune() {
    docker container prune
    docker image prune --all
    docker container ls --all
    docker image ls --all
}

# Print all containers and images visible to podman.
podman_print() {
    podman container ls --all
    podman container ls --external || _=$?
    podman image ls --all
}

# Prune everything related to podman.
podman_prune() {
    podman container prune
    podman image prune --all
    podman image prune --external
    podman system prune --all
    podman system prune --external
}

# Taken from
# https://github.com/robbyrussell/oh-my-zsh/blob/a4f6a9964ceec3d222a8caa8eb3e5cf6027cfbab/plugins/python/python.plugin.zsh#L6
pyclean() {
    PYCLEAN_PLACES=${*:-'.'}
    find ${PYCLEAN_PLACES} -type f -name "*.py[co]" -delete
    find ${PYCLEAN_PLACES} -type d -name "__pycache__" -delete
    find ${PYCLEAN_PLACES} -type d -name ".mypy_cache" -delete
    find ${PYCLEAN_PLACES} -type d -name ".pytest_cache" -delete
    find ${PYCLEAN_PLACES} -type d -name ".ruff_cache" -delete
    find ${PYCLEAN_PLACES} -type d -name "htmlcov" -delete
}

spack-checksum-add() {
    spack checksum --batch --add-to-package ${1}
}

# Remove Spack-generated modules from the MODULEPATH (module avail, module
# load, ...).
spack_remove_modulepath() {
    MODULEPATH="$(echo "${MODULEPATH}" | tr ':' '\n' | sed '/spack/d' | tr '\n' ':')"
    export MODULEPATH
}

# Attach to a tmux server if one is running, otherwise start it under systemd.
tmux-attach-or-new() {
    if tmux has-session 2> /dev/null; then
        tmux attach-session
    elif command -v systemd-run > /dev/null 2>&1; then
        name=tmux-server
        if [[ "$(systemctl --user show --property=LoadState --value "${name}".scope)" == "loaded" ]]; then
            {
                echo "tmux-attach-or-new: no tmux server found, but ${name}.scope is still loaded."
                echo "These units and processes are left over:"
                echo
                systemctl --user show --property=ConsistsOf --value "${name}".scope |
                    xargs systemctl --user status --no-pager --full --lines=0 "${name}".scope
                echo
                echo "To stop a leftover unit and all its processes: systemctl --user stop <unit>"
            } >&2
            return 1
        fi
        systemd-run --user --scope --quiet --collect --unit="${name}" -- tmux new-session
    else
        tmux new-session
    fi
}

# If the SSH agent socket is gone, use the one that tmux got from the client
# that attached last.  A shell in tmux otherwise keeps the socket path of the
# SSH connection it was started from, even after that connection closes.
_tmux_refresh_ssh_auth_sock() {
    if [[ -z "${TMUX}" ]] || [[ -S "${SSH_AUTH_SOCK}" ]]; then
        return 0
    fi
    local sock
    sock="$(tmux show-environment SSH_AUTH_SOCK 2> /dev/null)"
    sock="${sock#SSH_AUTH_SOCK=}"
    if [[ -S "${sock}" ]]; then
        export SSH_AUTH_SOCK="${sock}"
    fi
}

# zsh can run this before each command, but bash only before each prompt.
if [[ -n "${ZSH_VERSION}" ]]; then
    if [[ "${preexec_functions[*]}" != *_tmux_refresh_ssh_auth_sock* ]]; then
        preexec_functions+=(_tmux_refresh_ssh_auth_sock)
    fi
elif [[ "${PROMPT_COMMAND[*]}" != *_tmux_refresh_ssh_auth_sock* ]]; then
    PROMPT_COMMAND="_tmux_refresh_ssh_auth_sock${PROMPT_COMMAND:+; ${PROMPT_COMMAND}}"
fi
