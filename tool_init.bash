#!/usr/bin/env bash

# Lazy stubs for tools that define shell functions.
# Child shells inherit environment variables but not functions, so every
# shell sources this file:
#
# - zsh, from zshenv;
# - interactive bash, from bashrc and bash_profile;
# - non-interactive bash, through BASH_ENV (set in path_exports.bash).
#
# Each stub loads the real tool the first time it is called, and then runs
# it.  It must stay fast and must not print anything.  It needs NVM_DIR and
# SPACK_ROOT from path_exports.bash.  A stub is not defined again if the
# function already exists, so sourcing this file twice is safe.

if [ -n "${NVM_DIR:-}" ] && [ -s "${NVM_DIR}"/nvm.sh ]; then
    __lazy_load_nvm() {
        unset -f __lazy_load_nvm nvm
        # nvm.sh defines nvm and puts the default node on PATH.
        # shellcheck source=/dev/null
        . "${NVM_DIR}"/nvm.sh
    }
    if ! typeset -f nvm > /dev/null; then
        nvm() {
            __lazy_load_nvm
            nvm "$@"
        }
    fi
    # Only when no other node is on PATH.  These stubs remove themselves.
    for __cmd in node npm npx corepack; do
        if ! command -v "${__cmd}" > /dev/null; then
            eval "${__cmd}() {
                unset -f node npm npx corepack
                if typeset -f __lazy_load_nvm >/dev/null; then __lazy_load_nvm; fi
                ${__cmd} \"\$@\"
            }"
        fi
    done
    unset __cmd
fi

if [ -n "${SPACK_ROOT:-}" ] && [ -f "${SPACK_ROOT}"/share/spack/setup-env.sh ]; then
    if ! typeset -f spack > /dev/null; then
        spack() {
            unset -f spack
            # setup-env.sh defines the spack function, which "spack load" and
            # "spack env activate" need.
            # shellcheck source=/dev/null
            . "${SPACK_ROOT}"/share/spack/setup-env.sh
            spack "$@"
        }
    fi
fi

if command -v rbenv > /dev/null 2>&1; then
    if ! typeset -f rbenv > /dev/null; then
        rbenv() {
            unset -f rbenv
            if [ -n "${ZSH_VERSION:-}" ]; then
                eval "$(command rbenv init - --no-rehash zsh)"
            else
                eval "$(command rbenv init - --no-rehash bash)"
            fi
            rbenv "$@"
        }
    fi
fi

# Homebrew Lmod (macOS).
if [ -f /opt/homebrew/opt/lmod/init/profile ]; then
    if ! typeset -f module > /dev/null; then
        __lazy_load_lmod() {
            unset -f __lazy_load_lmod module ml
            # shellcheck source=/dev/null
            . /opt/homebrew/opt/lmod/init/profile
        }
        module() {
            __lazy_load_lmod
            module "$@"
        }
        ml() {
            __lazy_load_lmod
            ml "$@"
        }
    fi
fi

if [ -n "${ZSH_VERSION:-}" ] && [ -d "${HOMEBREW_PREFIX:-}"/share/zsh/site-functions ]; then
    case ":${FPATH:-}:" in
        *:"${HOMEBREW_PREFIX}"/share/zsh/site-functions:*) ;;
        *)
            # shellcheck disable=SC2034  # fpath is read by zsh's compinit
            fpath=("${HOMEBREW_PREFIX}"/share/zsh/site-functions "${fpath[@]}")
            ;;
    esac
fi
