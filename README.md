# gmod-git-yolk

Образ для Pterodactyl: стандартный `ghcr.io/pterodactyl/games:source` + git.
Перед запуском srcds обновляет `garrysmod/addons` и гейммод из git-репозиториев
(доступ по read-only deploy key), потом запускает обычный entrypoint Pterodactyl.

Образ: `ghcr.io/<владелец>/gmod-git-yolk:latest`. Секретов в нём нет: адреса
репозиториев и ключи задаются на сервере.

## Переменные egg'а

| Переменная | Что делает |
| --- | --- |
| `GIT_UPDATE` | `1` = обновлять при старте, иначе ничего не делает |
| `ADDONS_REPO` | ssh-адрес репозитория для `garrysmod/addons` |
| `GIT_BRANCH` | ветка для addons (по умолчанию `main`) |
| `GM_REPO` | ssh-адрес репозитория гейммода |
| `GM_DIR` | папка гейммода в `garrysmod/gamemodes/` (по умолчанию `darkrp`) |
| `GM_BRANCH` | ветка гейммода (по умолчанию `main`) |

## Ключи на сервере

`/home/container/.ssh/addons_key` и `/home/container/.ssh/gamemode_key` —
приватные ключи, публичные части добавлены в репозитории как Deploy keys без записи.
