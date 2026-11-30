#!/bin/bash
# Updates the server code from git before srcds starts.
# The image runs it before the stock Pterodactyl entrypoint.
# Any failure = the server starts with the code it already has.
#
# Variables (set in the egg):
#   GIT_UPDATE   1 = update, anything else = do nothing
#   ADDONS_REPO  SSH address of the repository for garrysmod/addons (empty = skip)
#   GIT_BRANCH   branch for addons, default main
#   GM_REPO      SSH address of the repository for garrysmod/gamemodes/<GM_DIR> (empty = skip)
#   GM_DIR       gamemode folder name, default darkrp
#   GM_BRANCH    branch for the gamemode, default main
# Keys: /home/container/.ssh/addons_key and /home/container/.ssh/gamemode_key

if [ "${GIT_UPDATE}" != "1" ]; then
    echo "[deploy] git update disabled (GIT_UPDATE=${GIT_UPDATE:-unset})"
    exit 0
fi

ROOT=/home/container
KEYS="$ROOT/.ssh"

# Wings runs the container as a host uid that has no /etc/passwd entry,
# and ssh refuses to run without one. Provide it for this script only.
if ! getent passwd "$(id -u)" >/dev/null; then
    echo "container:x:$(id -u):$(id -g)::$ROOT:/bin/bash" > /tmp/deploy_passwd
    export LD_PRELOAD=libnss_wrapper.so NSS_WRAPPER_PASSWD=/tmp/deploy_passwd NSS_WRAPPER_GROUP=/etc/group
fi

g() { git -c safe.directory='*' -C "$DIR" "$@"; }

sync_repo() {
    local DIR="$1" url="$2" key="$3" branch="$4"

    if [ -z "$url" ]; then
        echo "[deploy] $DIR: no repository set, skipped"
        return
    fi
    if [ ! -f "$KEYS/$key" ]; then
        echo "[deploy] no key at $KEYS/$key, $DIR skipped"
        return
    fi
    chmod 600 "$KEYS/$key"
    mkdir -p "$DIR"

    # First run: turn the existing folder into a repository in place.
    # Ignored files (local configs, content) are never touched.
    if [ ! -d "$DIR/.git" ]; then
        echo "[deploy] $DIR: first run, initialising repository"
        g init -q && g remote add origin "$url" || return
    fi
    g remote set-url origin "$url"
    g config core.sshCommand "ssh -i $KEYS/$key -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$KEYS/known_hosts"

    echo "[deploy] $DIR: fetching branch $branch"
    if timeout 600 git -c safe.directory='*' -C "$DIR" fetch -q --depth 1 origin "$branch"; then
        g reset -q --hard FETCH_HEAD && g log -1 --format="[deploy] $DIR: %h %s"
    else
        echo "[deploy] $DIR: fetch failed, starting with the old code"
    fi
}

sync_repo "$ROOT/garrysmod/addons" "${ADDONS_REPO}" addons_key "${GIT_BRANCH:-main}"
sync_repo "$ROOT/garrysmod/gamemodes/${GM_DIR:-darkrp}" "${GM_REPO}" gamemode_key "${GM_BRANCH:-main}"

exit 0
