# litePanel addons

The official addon registry for [litePanel](https://github.com/toscani-tenekeu/litepanel).

litePanel installs only what is strictly needed. Everything else, like web servers, PHP, databases, mail or security tools, comes from here as an addon. Admins install them from **Addons → Catalog** in the panel.

## Addons

| Addon | What it does | Systems |
|---|---|---|
| [nginx](addons/nginx) | A website for every domain and subdomain, with aliases, a suspended page and a "bandwidth limit reached" (509) page for accounts over their package (at once on the core's `account.bandwidth_exceeded` event). A *Websites* page picks each site's document root (`public`, `public/public` for Laravel, `public/dist` for a React or Vue build...) and a single-page app mode | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [PHP](addons/php) | PHP-FPM, one on-demand pool per account running as that account's user, with the pgsql, sqlite3, bcmath and redis extensions, plus Composer and WP-CLI. Needs nginx | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Apache](addons/apache) | A third web engine behind nginx, picked per website: .htaccess, mod_rewrite, PHP in the account's own PHP-FPM pool. Listens on 127.0.0.1 only. Needs nginx and PHP | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [SSL certificates](addons/ssl) | Let's Encrypt for every site, issued when a domain is added and renewed automatically. Needs nginx | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [MariaDB](addons/mariadb) | Databases for every account, each with its own user. Accounts manage them on a *Databases* page | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [DNS server](addons/dns) | PowerDNS: a zone for every domain, and a *DNS records* page for accounts | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Mail](addons/mail) | Postfix, Dovecot and DKIM: mailboxes in each account's home, forwarders, and a *Mail DNS* page | Ubuntu 24.04, Debian 12, AlmaLinux, Rocky, CentOS Stream (Dovecot 2.3) |
| [Webmail](addons/webmail) | SnappyMail in the browser for every mailbox. Needs nginx, PHP and Mail | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Alerts](addons/alerts) | Disk, memory, load, services and certificates; alerts by email, Telegram or webhook | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Malware scan](addons/malware) | Weekly ClamAV scan; accounts see and delete what was found | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [VPS (containers)](addons/vps) | Accounts run their own Ubuntu, Debian or AlmaLinux servers (Incus), with root over SSH and CPU and memory limits. Needs core 0.5.0 | Ubuntu, Debian, AlmaLinux 9, Rocky 9, CentOS Stream 9 (Incus has no EL 10 package yet) |
| [Docker](addons/docker) | Docker Engine and Compose; the admin runs Compose stacks from a page. Needs core 0.5.0 | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [One-click apps](addons/apps) | WordPress on any domain in one step, with its own database. Needs nginx, PHP and MariaDB | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Backups](addons/backup) | Daily backups of files and databases, optional SFTP copy, restore by the account itself | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [SFTP access](addons/sftp) | SFTP for accounts with a password or SSH key; no shell, no tunnels | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [SSH access](addons/ssh) | Real shell over SSH per package (keys only by default, no tunnels, optional bubblewrap jail), with the account's own PHP, Node.js, Python | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Node.js apps](addons/nodejs) | Run Node.js apps on a domain, each as the account's user, with versions from nodejs.org | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Python apps](addons/python) | Run Python apps on a domain, each in its own virtual environment, with several Python versions | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Ruby apps](addons/ruby) | Run Ruby apps (Rack, Sinatra, Rails) on a domain, with Bundler and several Ruby versions | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Cron jobs](addons/cron) | Scheduled commands that run as the account's own user, with its PATH (its PHP, Node.js and Python versions) | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |
| [Fail2ban](addons/fail2ban) | Bans IPs that keep failing to sign in over SSH or to litePanel | Ubuntu, Debian, AlmaLinux, Rocky, CentOS Stream |

## How the registry is trusted

- `index.json` lists every addon with the SHA-256 of its archive. `index.json.sig` is an Ed25519 signature of that file.
- litePanel downloads both over HTTPS and checks the signature against keys built into the litePanel binary. It then checks the archive's SHA-256 before unpacking it. A failed check means nothing is installed.
- Archives can't contain links, absolute paths or `..`, and every script path must stay inside the addon folder.
- Installed addons live in `/var/lib/litepanel-addons`, which only root can write.

Addon scripts run as **root**, so only install addons you trust.

## Writing an addon

An addon is a folder with an `addon.toml` and shell scripts.

```
my-addon/
  addon.toml
  install.sh
  uninstall.sh
  configure.sh        # optional, runs when settings are saved
  hooks/domain-added.sh
  actions/status.sh
```

### `addon.toml`

```toml
id = "my-addon"                 # lowercase letters, digits, dashes
name = "My addon"
version = "1.0.0"               # x.y.z
description = "One sentence about what it does."
author = "You"
homepage = "https://..."
category = "Security"
core = ">=0.2.0"                # litePanel versions it works with
families = ["debian", "rhel"]   # leave out to allow both
services = ["my-daemon.service"]  # shown with their state in the panel
permissions = [                 # shown to the admin before install
  "Installs the my-daemon package",
  "Writes /etc/my-daemon/litepanel.conf",
]

[scripts]
install = "install.sh"          # also runs on update, with LP_UPGRADE=1
uninstall = "uninstall.sh"
configure = "configure.sh"
enable = "enable.sh"
disable = "disable.sh"

[hooks]
"domain.added" = "hooks/domain-added.sh"

[[settings]]
key = "port"                    # becomes LP_SETTING_PORT
label = "Port"
type = "number"                 # text, password, number, bool, select
default = 8080
min = 1024
max = 65535
help = "Shown under the field."

[[actions]]
id = "status"
label = "Show status"
script = "actions/status.sh"
confirm = ""                    # text of a confirmation dialog, if any
danger = false
```

### Pages for accounts

An addon can give hosting accounts a page of their own, like *Databases* or *DNS records*. It declares a list with columns, a create form and row buttons, and the panel draws them:

```toml
[[resources]]
id = "databases"
label = "Databases"
icon = "database"            # database, dns, globe, folder, puzzle...
list = "pages/list.sh"       # prints a JSON array; each item needs an "id"
create = "pages/create.sh"   # optional
delete = "pages/delete.sh"   # optional, gets LP_ROW_ID
columns = [{ key = "name", label = "Database" }, { key = "size", label = "Size" }]

[[resources.fields]]
key = "name"
label = "Name"
type = "name"                # text, name, password, number, select, domain, bool, textarea
required = true

[[resources.row_actions]]
id = "password"
label = "New password"
script = "pages/password.sh"
confirm = "Make a new password?"
```

These scripts get `LP_USER` (the account), `LP_HOME`, `LP_DOMAINS` (its domains, separated by spaces) and `LP_INPUT_<KEY>` for each form field. **They run as root, so they must check that what they touch belongs to `LP_USER`.** Whatever a script prints is shown to the account; print a generated password, for example. An item with `"deletable": false` has no delete button. A create button without fields asks `create_confirm` and runs directly; use it for actions like "Back up now". Long jobs should start in the background (for example with `systemd-run`) and return at once, since scripts get two minutes.

Row buttons get `LP_ACTION` (the button's `id`), so one script can serve several buttons. A `textarea` field takes several lines (up to `max_length`, 20000 by default), for example to paste a config file.

**Pages for the admin** (litePanel 0.5.0 and newer): add `scope = "admin"` to a `[[resources]]` entry. The page appears in the admin's sidebar under Server instead of for hosting accounts. Its scripts get `LP_ROLE=admin` and an empty `LP_USER`. The Docker addon's stacks page works this way.

**Package limits** (litePanel 0.20.0 and newer): an addon can let packages cap how many of something an account has. Declare it once:

```toml
[[limits]]
id = "vps"            # lowercase letters, digits and _
label = "Servers (VPS)"
help = "How many VPS an account on this package can have."
```

The package form then shows a number box for it (0 means unlimited), and a reseller cannot give its accounts more than its own package allows. Page scripts get `LP_LIMIT_<ID>` (here `LP_LIMIT_VPS`): the account's package value, or empty when unlimited. The addon counts and refuses itself, before doing any work; see the VPS addon's `pages/create.sh`.

### Translations

The panel speaks English and French (litePanel 0.8.0 and newer for addon text). An addon translates its own text with a `[translations.<language>]` table at the end of `addon.toml`: the English text exactly as written in the manifest, then the translation.

```toml
[translations.fr]
"Cron jobs" = "Tâches planifiées"
"New cron job" = "Nouvelle tâche planifiée"
"Every hour" = "Toutes les heures"
"Job {0} added." = "Tâche {0} ajoutée."
```

- Everything shown from the manifest can be translated: the name, description, category, permissions, settings (labels, help, choices), actions, page labels and descriptions, columns, fields, buttons and confirmations.
- Choices in a `select` are translated on screen only. Scripts still receive the English value, so `case` statements keep working.
- A fixed message a script prints can be translated too, including values: `{0}`, `{1}`... match whatever the script put there (the fixed part must be at least 12 characters).
- The catalog shows the name, description, category and permissions in the reader's language before the addon is installed.
- Older panels ignore the table, so translations never stop an addon from installing.

### What scripts receive

Scripts run as root with `/bin/bash`, a clean environment and the addon folder as the working directory.

| Variable | |
|---|---|
| `LP_FAMILY` | `debian` (Ubuntu, Debian) or `rhel` (AlmaLinux, Rocky, CentOS Stream) |
| `LP_ADDON_DIR` | the installed addon folder |
| `LP_DATA_DIR` | a folder of the addon's own that survives updates |
| `LP_SETTING_<KEY>` | each setting; booleans are `1` or `0` |
| `LP_EVENT` | for hooks, the event name |
| `LP_UPGRADE` | for install, `1` when updating |

Hooks also get the event data as `LP_EVENT_<KEY>` variables (`LP_EVENT_DOMAIN`, `LP_EVENT_USERNAME`...). Lists are joined with spaces.

Two more manifest keys help addons work together: `requires = ["nginx"]` (install refuses until nginx is installed) and `order = 20` (hooks run from low to high; nginx is 10, PHP 20, SSL 30).

stdin carries JSON: `{"event": ..., "data": {...}, "settings": {...}}`. A script that exits non-zero has failed. Its output is shown in the panel (install, settings and actions) or on the Tasks page (hooks).

### Events

| Event | `data` |
|---|---|
| `account.created` | `username`, `role`, `email`, `home`, `package` (limits) |
| `account.package_changed` | `username`, `home`, `package` |
| `account.features_changed` | `username`, `home`, `off` (every feature turned off for the account, including its package and reseller) |
| `account.bandwidth_exceeded` | `username`, `home`, `month` (YYYY-MM), `used_mb`, `limit_mb`; once per account and month (core 0.26.3 or newer) |
| `account.suspended` / `account.unsuspended` | `username`, `home` |
| `account.deleted` | `username`, `home`, `domains` |
| `domain.added` | `domain`, `kind` (`domain`, `subdomain`, `alias`), `parent`, `username`, `home` |
| `domain.removed` | same as `domain.added` |
| `server.hostname_changed` | `hostname`, `previous` (core 0.10.0 and newer) |
| `server.certificate_changed` | `domain`, `cert`, `key`: the panel's own Let's Encrypt certificate, issued or renewed (core 0.10.0 and newer) |

Hooks run one after another, in the order things happen, with a 3-minute limit each. An addon that uses the `server.*` events needs `core = ">=0.10.0"`.

### Webhooks

An addon that takes pushes from outside (GitHub, GitLab, Gitea...) declares one script, at the top of `addon.toml` (core 0.28.0 or newer, so `core = ">=0.28.0"`):

```toml
webhook = "webhook.sh"
```

The panel then answers `POST https://<panel-host>:<port>/hook/<addon-id>/<token>` with no sign-in. The token must be 32 to 64 hex characters. The panel rate limits each address, accepts at most 64 KB of body, answers `202` at once and runs the script in the background (60-second limit). **It does not check the token or the signature: the script does**, so keep your own tokens and secrets, compare them in constant time and refuse (exit non-zero) anything that does not match.

| | |
|---|---|
| stdin | the request body, as it was sent (the signature is computed over these exact bytes) |
| `LP_TOKEN` | the `<token>` of the address |
| `LP_HOOK_SIGNATURE` | the `X-Hub-Signature-256` header (GitHub) |
| `LP_HOOK_GITEA_SIGNATURE` | the `X-Gitea-Signature` header |
| `LP_HOOK_GITLAB_TOKEN` | the `X-Gitlab-Token` header |
| `LP_HOOK_EVENT` | the `X-GitHub-Event`, `X-Gitea-Event` or `X-Gitlab-Event` header |
| `LP_PANEL_URL` | where the panel is reached, like `https://panel.example.com:8899`, to show the full address to the user |

The script's output goes to the panel's log (`journalctl -u litepanel`), never to the caller. Scripts of addons that do not declare `webhook`, or that are disabled, are never run.

### Try it locally

On a test server, as root:

```sh
litepanel addon install-dir ./my-addon
litepanel addon list
```

### Account PATH contract

The web Terminal and SSH give each hosting account the PATH in `/etc/litepanel/path/<username>`: one line of colon-separated absolute folders, root-owned and not writable by anyone else (the core ignores the file otherwise). The **Account tools** addon owns it: addons that add a language or version should run `/usr/local/lib/litepanel/account-path sync [username]` (all accounts without a name) after they install, remove or change a version or an account's app, and must never write the file themselves. Per-account symlinks (such as `php`) live in `/usr/local/lib/litepanel/bin/<username>/`.

## Publishing (maintainers)

```sh
litepanel addon build-registry . /root/.config/litepanel/registry.key
git add -A && git commit -m "..." && git push
```

`build-registry` packs each `addons/*` folder into `dist/`, writes `index.json` and signs it. Bump an addon's `version` for every change, so servers see the update.

## Publishing your own source

Anyone can publish addons outside this registry (litePanel 0.9.0 and newer). Admins add your source on **Addons → Sources**.

1. Make a signing key once, and keep the private file secret:
   ```sh
   litepanel addon keygen ./my-source.key
   # Public key: 4403f83a...   <- give this to the admins who add your source
   ```
2. Put your addons in `addons/<id>/` (same format as above), then build and sign:
   ```sh
   litepanel addon build-registry . ./my-source.key
   ```
3. Serve the folder over HTTPS (any static host works, including a GitHub repository through `raw.githubusercontent.com`). The address admins enter is the folder that holds `index.json` and `index.json.sig`.

How the panel treats your source:

- Its index must be signed with **your** key. The official key can't sign for you, and yours can't sign for the official source.
- Your addons can't use the name of an official addon (`nginx`, `mail`...). Pick your own ids, for example with a prefix.
- Your addons are marked with your source's name, and the install dialog warns that litePanel did not review them.
- An addon updates only from the source it was installed from.

## License

litePanel addons are free software under the [GNU AGPL-3.0](LICENSE).
