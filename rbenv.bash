#!/usr/bin/env bash

if [[ -z "${RBENV_ROOT}" ]]; then
    rbenv_root="${HOME}/.rbenv"
    [[ -d "${rbenv_root}" ]] && export RBENV_ROOT="${rbenv_root}"
fi

if [[ -n "${RBENV_ROOT}" ]]; then
    prepend_to_path "${RBENV_ROOT}"/shims
fi
