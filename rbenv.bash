#!/usr/bin/env bash

if [[ -z "${RBENV_ROOT}" ]]; then
    rbenv_root="${HOME}/.rbenv"
    [[ -d "${rbenv_root}" ]] && export RBENV_ROOT="${rbenv_root}"
fi

if command -v rbenv >&/dev/null; then
    if [ -n "$ZSH_VERSION" ]; then
        eval "$(rbenv init - --no-rehash zsh)"
    elif [ -n "$BASH_VERSION" ]; then
        eval "$(rbenv init - --no-rehash bash)"
    fi
fi
