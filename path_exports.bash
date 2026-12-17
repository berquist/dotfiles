#!/usr/bin/env bash

# path.sh only defines functions.  Functions are not exported to child shells,
# so source it before the guard.
# shellcheck source=/dev/null
source "${HOME}"/dotfiles/path.sh

if [ -n "$__SOURCED_PATH_EXPORTS" ]; then return; fi
# echo "running path_exports"
export __SOURCED_PATH_EXPORTS=1

export LSP_USE_PLISTS=true
# This messes with nvm.
# export npm_config_prefix="${HOME}"/.node_modules
export RIPGREP_CONFIG_PATH="${HOME}"/dotfiles/ripgreprc

# Stop using pyenv
# try_source "${HOME}"/dotfiles/pyenv.bash
try_source "${HOME}"/dotfiles/rbenv.bash
prepend_to_path "${HOME}"/personal_scripts
prepend_to_path "${HOME}"/opt/bin
prepend_to_path "${HOME}"/.local/bin
prepend_to_path "${HOME}"/repositories/rmsd/rmsd
prepend_to_path "${HOME}"/opt/bin/scripts
# prepend_to_path "${HOME}"/.node_modules/bin
prepend_to_path "${HOME}"/go/bin
# prepend_to_path "${HOME}/.poetry/bin"
prepend_to_path "${HOME}/.cargo/bin"
prepend_to_path "${HOME}/.nimble/bin"
prepend_to_path "${HOME}/.juliaup/bin"
prepend_to_path "${HOME}/.luarocks/bin"
prepend_to_path "${HOME}/.pixi/bin"
prepend_to_path "${HOME}/.rbenv/bin"
prepend_to_path "${HOME}/.lmstudio/bin"

NVM_DIR="$HOME/.nvm"
if [ -d "${NVM_DIR}" ]; then
    export NVM_DIR
    # shellcheck source=/dev/null
    source "${NVM_DIR}"/nvm.sh
fi

export apps="${HOME}"/opt/apps

uname="$(uname)"
# shellcheck disable=SC2034  # hostname is read by dotfiles/zshenv after sourcing
if [[ "${uname}" == "Darwin" ]]; then
    hostname="$(scutil --get LocalHostName)"
else
    hostname="$(hostname -s)"
fi

for dir in \
    "${HOME}"/data/development/github/forks/python/spack/spack \
    "${HOME}"/data/development/forks/spack \
    "${HOME}"/development/github/forks/python/spack/spack \
    "${HOME}"/development/personal/forks/spack \
    "${HOME}"/development/forks/spack \
    "${HOME}"/data/repositories/spack \
    "${HOME}"/spack; do
    if [ -d "${dir}" ]; then
        export SPACK_ROOT="${dir}"
        break
    fi
done
unset dir

if [[ "${uname}" == "Darwin" ]]; then
    try_source /opt/homebrew/opt/lmod/init/profile
fi

# shellcheck source=/dev/null
[[ -d "${SPACK_ROOT}" ]] && source "${SPACK_ROOT}"/share/spack/setup-env.sh

nix_daemon_path='/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
if [[ ! $(command -v nix) && -e ${nix_daemon_path} ]]; then
    # shellcheck source=/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
    source ${nix_daemon_path}
fi
