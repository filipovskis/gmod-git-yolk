#!/bin/bash
# Обновляет код сервера из git перед стартом srcds.
# Запускается образом до стандартного entrypoint Pterodactyl.
# Любая ошибка = сервер стартует на старом коде.
#
# Переменные (задаются в egg'е):
#   GIT_UPDATE   1 = обновлять, иначе скрипт ничего не делает
#   ADDONS_REPO  ssh-адрес репозитория для garrysmod/addons   (пусто = пропустить)
#   GIT_BRANCH   ветка для addons, по умолчанию main
#   GM_REPO      ssh-адрес репозитория для garrysmod/gamemodes/<GM_DIR> (пусто = пропустить)
#   GM_DIR       папка гейммода, по умолчанию darkrp
#   GM_BRANCH    ветка для гейммода, по умолчанию main
# Ключи: /home/container/.ssh/addons_key и /home/container/.ssh/gamemode_key

if [ "${GIT_UPDATE}" != "1" ]; then
    echo "[deploy] обновление из git выключено (GIT_UPDATE=${GIT_UPDATE:-не задано})"
    exit 0
fi

ROOT=/home/container
KEYS="$ROOT/.ssh"

# Wings запускает контейнер под uid хоста, которого нет в /etc/passwd,
# а ssh без такой записи не работает. Подсовываем её только этому скрипту.
if ! getent passwd "$(id -u)" >/dev/null; then
    echo "container:x:$(id -u):$(id -g)::$ROOT:/bin/bash" > /tmp/deploy_passwd
    export LD_PRELOAD=libnss_wrapper.so NSS_WRAPPER_PASSWD=/tmp/deploy_passwd NSS_WRAPPER_GROUP=/etc/group
fi

g() { git -c safe.directory='*' -C "$DIR" "$@"; }

sync_repo() {
    local DIR="$1" url="$2" key="$3" branch="$4"

    if [ -z "$url" ]; then
        echo "[deploy] $DIR: адрес репозитория не задан, пропуск"
        return
    fi
    if [ ! -f "$KEYS/$key" ]; then
        echo "[deploy] нет ключа $KEYS/$key, $DIR пропущен"
        return
    fi
    chmod 600 "$KEYS/$key"
    mkdir -p "$DIR"

    # Первый запуск: превращаем существующую папку в git-репозиторий на месте.
    # Файлы, которых нет в репозитории (игнорируемые конфиги, контент), не трогаются.
    if [ ! -d "$DIR/.git" ]; then
        echo "[deploy] $DIR: первый запуск, создаю репозиторий"
        g init -q && g remote add origin "$url" || return
    fi
    g remote set-url origin "$url"
    g config core.sshCommand "ssh -i $KEYS/$key -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$KEYS/known_hosts"

    echo "[deploy] $DIR: скачиваю ветку $branch"
    if timeout 600 git -c safe.directory='*' -C "$DIR" fetch -q --depth 1 origin "$branch"; then
        g reset -q --hard FETCH_HEAD && g log -1 --format="[deploy] $DIR: %h %s"
    else
        echo "[deploy] $DIR: скачать не удалось, старт на старом коде"
    fi
}

sync_repo "$ROOT/garrysmod/addons" "${ADDONS_REPO}" addons_key "${GIT_BRANCH:-main}"
sync_repo "$ROOT/garrysmod/gamemodes/${GM_DIR:-darkrp}" "${GM_REPO}" gamemode_key "${GM_BRANCH:-main}"

exit 0
