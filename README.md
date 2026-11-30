# gmod-git-yolk

A [Pterodactyl](https://pterodactyl.io) image for Garry's Mod servers that pulls your server code
from git on every start.

It is the stock `ghcr.io/pterodactyl/games:source` image plus `git` and a small script. Before
the normal Pterodactyl entrypoint runs (SteamCMD update, then `srcds_run`), the script updates:

- `garrysmod/addons` from one repository;
- `garrysmod/gamemodes/<name>` from another (optional).

Deploying becomes: push to your branch, restart the server.

```
ghcr.io/filipovskis/gmod-git-yolk:latest
```

The image contains no secrets. Repository addresses and keys live on your server, so it works
with **private repositories** through read-only deploy keys.

## How it works

- On start the container runs `deploy_update.sh`, then hands over to the stock `/entrypoint.sh`.
  Your egg's startup command stays unchanged.
- For each configured repository it does a shallow `git fetch` of the branch and
  `git reset --hard` to it.
- **Files ignored by your `.gitignore` are never touched**: local configs, content, uploaded
  materials and so on. `git clean` is never run.
- On the first run the existing folder is turned into a repository in place. Files tracked by
  the repository are overwritten with the branch's version. Untracked files are kept, including
  ones that were deleted from the repository earlier.
- If anything fails (no key, GitHub down, timeout), it prints a message and the server starts
  on the code it already has.
- With `GIT_UPDATE` not set to `1` it does nothing, so the image behaves exactly like the stock
  one.

Every line it prints starts with `[deploy]`, so you can find them in the console.

## Setup

### 1. Deploy keys

Create one key pair per repository. GitHub does not allow the same deploy key on two
repositories. Leave the passphrase empty.

```sh
ssh-keygen -t ed25519 -C "pterodactyl addons" -f addons_key
ssh-keygen -t ed25519 -C "pterodactyl gamemode" -f gamemode_key
```

In each GitHub repository open **Settings → Deploy keys → Add deploy key**, paste the content of
the matching `.pub` file, and **leave "Allow write access" unchecked**.

Upload the private keys (without `.pub`) to the server through the panel's file manager or SFTP:

```
/home/container/.ssh/addons_key
/home/container/.ssh/gamemode_key
```

Anyone with file access to the server can read these keys. They are read-only, so the most they
allow is downloading the code.

### 2. Egg

In **Admin → Nests → your Garry's Mod egg**:

1. **Configuration → Docker Images**: add a line, keeping the stock image for easy rollback:
   ```
   GMod with git|ghcr.io/filipovskis/gmod-git-yolk:latest
   ```
   The display name before `|` may only contain letters, digits, spaces and `- . / #`.
   Characters like `+` make the panel reject the field ("The docker images format is invalid").
2. **Variables**: create the variables below. Keep "Users Can Edit" **off**: whoever can change
   the repository or branch can run any code on the server.

| Environment variable | Example | Input rules | Meaning |
| --- | --- | --- | --- |
| `GIT_UPDATE` | `0` | `required\|string\|in:0,1` | `1` = update on start, anything else = do nothing |
| `ADDONS_REPO` | `git@github.com:you/addons.git` | `nullable\|string\|max:200` | SSH address for `garrysmod/addons`. Empty = skip |
| `GIT_BRANCH` | `main` | `required\|string\|max:64` | Branch for addons |
| `GM_REPO` | `git@github.com:you/gamemode.git` | `nullable\|string\|max:200` | SSH address for the gamemode. Empty = skip |
| `GM_DIR` | `darkrp` | `nullable\|string\|max:64` | Folder in `garrysmod/gamemodes/`. Default `darkrp` |
| `GM_BRANCH` | `main` | `required\|string\|max:64` | Branch for the gamemode |

**Don't name your variable `AUTO_UPDATE`.** The stock entrypoint already uses it to decide
whether to run the SteamCMD game update.

### 3. Server

Every existing server keeps its own copy of the egg settings, so for each one:

1. Take a backup (**Backups → Create Backup**). The first run overwrites tracked files.
2. **Admin → Servers → server → Startup**: pick `GMod with git` in **Docker Image**, set the
   variables, keep `GIT_UPDATE` at `0`, save and restart. The console should show
   `[deploy] git update disabled (GIT_UPDATE=0)` and the server starts as before.
3. Set `GIT_UPDATE` to `1` and restart. The first run downloads the whole tree, so it can take a
   few minutes. You should see:
   ```
   [deploy] /home/container/garrysmod/addons: first run, initialising repository
   [deploy] /home/container/garrysmod/addons: fetching branch main
   [deploy] /home/container/garrysmod/addons: 1a2b3c4 your last commit message
   ```

To roll back, set `GIT_UPDATE` to `0` or switch the Docker Image back to the stock one.

## Tips

- Edits made through the panel's file manager to **tracked** files are lost on the next restart.
  Make changes through git.
- Since code only changes on restart, consider keeping Lua refresh off (`-disableluarefresh`,
  `LUA_REFRESH=0` in the stock egg).

## Troubleshooting

| Console says | Meaning |
| --- | --- |
| `pull access denied`, `unauthorized` or `not found` while pulling | Wrong image name, or your fork's package is still private |
| `Permission denied (publickey)` | The `.pub` key is not added to the repository, or keys are swapped |
| `no key at /home/container/.ssh/...` | The private key is missing or has a different file name |
| `No user exists for uid` | The passwd workaround failed. Please open an issue with the log |
| `fetch failed, starting with the old code` on the first run | The download hit the 10-minute timeout. Restart again |

## Building your own

Fork the repository. The workflow in `.github/workflows/build.yml` pushes
`ghcr.io/<owner>/<repo>:latest` on every push to `main`, and every Monday to pick up base image
updates. New packages on ghcr.io start private: make yours public in the package settings, or
Wings will not be able to pull it.

Note that GitHub disables scheduled workflows in public repositories after 60 days without
activity. You can always rebuild by hand from **Actions → Build image → Run workflow**.

## License

MIT
