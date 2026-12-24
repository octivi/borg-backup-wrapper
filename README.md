# BorgBackup Wrapper

[![GitHub Releases](https://img.shields.io/github/v/release/octivi/borg-backup-wrapper?sort=semver)](https://github.com/octivi/borg-backup-wrapper/releases)
[![License: MIT](https://img.shields.io/github/license/octivi/borg-backup-wrapper)](https://choosealicense.com/licenses/mit/)
[![Conventional Commits](https://img.shields.io/badge/Conventional%20Commits-1.0.0-yellow.svg)](https://conventionalcommits.org/)
[![Semantic Versioning](https://img.shields.io/badge/SemVer-2.0.0-blue)](https://semver.org/spec/v2.0.0.html)

`borg-backup-wrapper` is a wrapper around the deduplicating archiver
[BorgBackup](https://www.borgbackup.org/) that streamlines everyday tasks across multiple
repositories.

BorgBackup is an excellent archiver offering deduplication, compression, and encryption.

## Requirements

- GNU/Linux with Bash 4.4 or newer, GNU coreutils (`cat`, `chmod`, `date`, `dirname`, `ln`, `mkdir`,
  `mktemp`, `rm`, `stat`), `sed` and `/proc/self/fd` for private log descriptors.
- Borg 1.x installed and available in `PATH`. BorgBackup Wrapper 2.0.1 checks that `borg --version`
  reports a Borg 1.x version in the form `1.MINOR.PATCH`, including recognized version suffixes,
  before operating on a repository. The development and CI version pinned in
  [`mise.toml`](mise.toml) is Borg 1.4.5. The functional, local-repository and recovery integration
  tests for this release were run with Borg 1.4.5. Other accepted Borg releases require independent
  verification of the options and features used by your jobs.
- [Octivi Bash Boilerplate (OBB)](https://github.com/octivi/bash-boilerplate) is embedded in the
  `borg-backup` script, so no separate OBB installation is required.

## Developer tools

Install the pinned development tools with [mise](https://mise.jdx.dev/).

```bash
mise install
mise exec -- borg --version
```

The installed wrapper uses `borg` from `PATH` and has no runtime dependency on mise.

`mise install` also installs the [Lefthook](https://lefthook.dev/) Git hooks for the repository,
including linked worktrees. The pre-commit hook runs all linters, and the pre-push hook runs all
linters and functional tests. Keep `mise` on your `PATH` when running Git.

Run the same checks as GitHub Actions manually:

```bash
mise run lint
mise run test
mise run check
```

The full functional suite requires Borg and runs integration tests in private temporary local
repositories. Terminal tests use `script` from util-linux. For mock-based tests alone, use
`mise exec -- ./tests/run --unit`. CI runs the full suite for branch pushes, pull requests and
release workflows. It also builds the Debian source and binary packages, checks them with Lintian,
and tests package installation, backup, restore and removal on Debian 12 and 13 and Ubuntu 24.04 and
26.04 LTS.

### Maintenance automation

Dependabot proposes weekly GitHub Actions updates. The weekly mise upgrade workflow proposes changes
to `mise.toml`, keeping Borg pinned to the latest available patch release in the supported 1.4.x
series. The annual copyright workflow updates header years. Both maintenance workflows can be
started manually and require `contents: write` and `pull-requests: write` to open their automated
pull requests. Enable **Allow GitHub Actions to create and approve pull requests** in the repository
Actions settings.

## Install

These installation examples download the published release. The remaining sections document
BorgBackup Wrapper 2.0.1. Downloading and checking the checksum from the same release detects
download corruption.

### Debian package

Releases include an architecture-independent `.deb` package for Debian 12 and 13 and Ubuntu 24.04
and 26.04 LTS. It uses Borg 1.x supplied by APT.

Choose a release tag that provides a Debian package, download and verify the package, then install
it using APT.

```sh
release_tag=v2.0.1
release_url="https://github.com/octivi/borg-backup-wrapper/releases/download/${release_tag}"
package="borg-backup-wrapper_${release_tag#v}-1_all.deb"
curl -fsSLO "${release_url}/${package}" \
  && curl -fsSLO "${release_url}/${package}.sha256sum" \
  && sha256sum -c "${package}.sha256sum" \
  && sudo apt install "./${package}"
```

The package installs `/usr/bin/borg-backup` and a configuration file at `/etc/borg-backup.conf`
(readable only by root). Edit the configuration with your repository and backup paths. The wrapper
sources the file as Bash code. See [Configuration reference](#configuration-reference) for all
settings.

```sh
sudoedit /etc/borg-backup.conf
sudo borg-backup list
```

For an existing repository, verify the archive list before scheduling backups. For a new repository,
run `sudo borg-backup init` once before the first backup. To run as a regular user, select a trusted
configuration file with `borg-backup -c FILE` or `BORG_CONFIG_FILE`. Keep it readable only by the
backup user.

Install a newer `.deb` using the same `apt install` command to upgrade. Local configuration and
repositories are preserved. `sudo apt remove borg-backup-wrapper` removes the application while
retaining the configuration. `sudo apt purge borg-backup-wrapper` also removes the packaged
configuration. Existing repositories are retained in both cases.

#### Migrating from a manual installation

Back up any existing `/etc/borg-backup.conf` before installing the package. Review the changes if
dpkg prompts you about the file. An earlier installation in `/usr/local/bin/borg-backup` takes
precedence over `/usr/bin/borg-backup` on a typical `PATH`. Update scheduled jobs and Ansible tasks
to use the packaged executable and retire the old copy after verifying the installation.

### Manual

```bash
release_version=2.0.1
release_url="https://github.com/octivi/borg-backup-wrapper/releases/download/v${release_version}"

curl -fsSLo borg-backup "${release_url}/borg-backup" \
  && curl -fsSLo borg-backup.sha256sum "${release_url}/borg-backup.sha256sum" \
  && actual_checksum=$(sha256sum -- borg-backup) \
  && printf '%s\n' "${actual_checksum}" | cmp -s - borg-backup.sha256sum \
  && sudo install -m 0755 borg-backup /usr/local/bin/borg-backup \
  || { echo "Download or installation failed." >&2; exit 1; }
```

### Ansible

```yaml
- name: "Install Borg Backup Wrapper"
  vars:
    release_version: 2.0.1
    release_url:
      "https://github.com/octivi/borg-backup-wrapper/releases/download/v{{ release_version }}"
  ansible.builtin.get_url:
    url: "{{ release_url }}/borg-backup"
    dest: "/usr/local/bin/borg-backup"
    owner: "root"
    group: "root"
    mode: "0755"
    checksum: "sha256:{{ release_url }}/borg-backup.sha256sum"
  register: "__borg_backup_wrapper_download"
  until: __borg_backup_wrapper_download is succeeded
  retries: 5
  delay: 2
```

## Quick start

Start in a checkout of the wrapper 2.0.1 source with Borg installed on `PATH`. Use a fresh shell
without other `BORG_*` settings. The example creates a private local repository using
[`borg-backup.conf.example`](borg-backup.conf.example), backs up files, and checks a restore. No
root privileges or SSH server are required.

```bash
(
  set -e
  export PATH="$PWD:$PATH"
  work_dir=$(mktemp -d "${TMPDIR:-/tmp}/borg-demo.XXXXXXXX")
  cp borg-backup.conf.example "$work_dir/backup.conf"
  chmod 600 "$work_dir/backup.conf"
  cd "$work_dir"
  mkdir -p source/skipped restore
  printf 'Hello from Borg!\n' > 'source/file with space'
  printf 'do not archive this\n' > source/ignored
  touch source/skipped/.NOBACKUP
  printf 'tagged directory content\n' > source/skipped/ignored

  read -rsp 'Repository passphrase: ' BORG_PASSPHRASE
  printf '\n'
  export BORG_PASSPHRASE

  borg-backup -c "$work_dir/backup.conf" init
  borg-backup -c "$work_dir/backup.conf" create+prune+check
  borg-backup -c "$work_dir/backup.conf" list --short
  archive=$(borg-backup -c "$work_dir/backup.conf" list --short)
  test -n "$archive"

  cd "$work_dir/restore"
  borg-backup -c "$work_dir/backup.conf" extract "$archive"
  cmp "$work_dir/source/file with space" 'source/file with space'
  test -f source/skipped/.NOBACKUP
  test ! -e source/ignored
  test ! -e source/skipped/ignored
  cd "$work_dir"

  borg-backup -c "$work_dir/backup.conf" prune --dry-run --list
  borg-backup -c "$work_dir/backup.conf" compact
  printf 'Demo repository and restored files: %s\n' "$work_dir"
)
```

This fresh repository contains one archive, so the example selects it automatically. For an existing
repository, choose an archive name from `list --short`. `extract` writes into the current working
directory. Restore to an empty directory and compare the files before relying on a backup. Run
`compact` periodically to reclaim space after retention or archive deletion.

### Remote repository over SSH

For an SSH-backed job, adapt the configuration to your server and choose a unique job name. Set up a
separate passphrase source and initialize the repository before the first backup.

```bash
BORG_REPO='ssh://backup@example.com:22/./repo-hostname'
BORG_BASE_DIR='/var/lib/borg-backup'
BORG_ENCRYPTION=repokey-blake2
BORG_ARCHIVE_NAME='{hostname}-www-{now:%Y-%m-%dT%H:%M:%S}'
BORG_OPTIONS_PRUNE=('--glob-archives={hostname}-www-*')
BORG_PATHS=('/etc' '/var/www')
BORG_OPTIONS_CREATE=('--one-file-system' '--exclude=/var/www/cache')
```

The wrapper sources the configuration as trusted Bash code. Keep it accessible only to its owner
(`chmod 600`) and in a directory that unauthorized users cannot modify. Store the passphrase
separately from the configuration and key export. Backing up `/etc` includes configuration files
that can contain credentials. Restrict repository access and make sure encryption and key recovery
cover those files.

The built-in create filters exclude `lost+found`, directories marked as caches and directories
containing `.NOBACKUP`. Marker files are retained via `--keep-exclude-tags`. `--noflags` disables
recording platform-specific file flags. Archive templates are evaluated by Borg. Use a job
identifier to distinguish backups on the same host. Two runs in the same second can generate the
same archive name, so allow a new second between runs using the same template.

## Progress output

`compact`, `check` and `extract` show progress automatically when standard error is a terminal.
Redirected and scheduled commands omit automatic progress. Use Borg's `--progress` (`-p`) to enable
it explicitly, or `--warning`, `--error` or `--critical` to suppress the default progress display.
The wrapper preserves Borg's diagnostics and exit code.

## Backup cycles

Use `create+prune`, `create+prune+check` or `prune+check` to run a sequence of operations on the
configured repository. A cycle stops at the first nonzero Borg exit code, including warnings, or
when writing a stage log summary fails. The wrapper restores strict shell settings after sourcing
configuration. Source paths are passed only to `create`. Use `--` before source paths that start
with a dash.

```bash
borg-backup -c /etc/borg-backup.conf create+prune+check --dry-run /etc
```

A cycle accepts `-n` or `--dry-run`, which simulates both creation and retention. The final `check`
performs an ordinary repository check. Use `-h` or `--help` for the wrapper's help. Other Borg
options belong in the corresponding `BORG_OPTIONS_CREATE` and `BORG_OPTIONS_PRUNE` arrays. In cycle
configurations, use complete long option names, with `--option=value` or a separate value, and
individual short options with separate values. Combined short options, abbreviated long options,
help, dry-run options and positional arguments in these arrays are rejected before any stage begins.

When `BORG_OPTIONS_CREATE` contains `--paths-from-stdin`, a create cycle buffers the list in a
private temporary file and rejects an empty list before creating an archive. Nonempty lists are
passed to Borg byte for byte, including custom delimiters such as NUL. Standalone `create` can still
create an empty archive, and `create -` treats stdin as file content, which may be empty. This check
covers the stdin source list. Verify the output of external path-producing commands and backup
exclusions separately, since a nonempty source list can still produce an archive with no backed-up
files.

## Passphrase sources

Borg handles the passphrase for encrypted repositories. The configuration or environment may set
`BORG_PASSPHRASE`, `BORG_PASSCOMMAND` or `BORG_PASSPHRASE_FD`. If more than one variable is set,
Borg uses `BORG_PASSPHRASE` first (including an explicitly empty value), then `BORG_PASSCOMMAND`,
then `BORG_PASSPHRASE_FD`. When all are unset, Borg can prompt interactively.

For unattended jobs, use a command that obtains the passphrase from a private file or secret store.
Borg runs this command directly and reads its stdout. Bash expands `${HOME}` in the configuration
before Borg runs the command. Keep the passphrase out of command arguments. For example, store the
passphrase in a file accessible only to the backup user (mode `0600`) and set:

```bash
BORG_PASSCOMMAND="cat \"${HOME}/.config/borg/passphrase\""
```

A file descriptor can provide the passphrase for a single Borg operation. When `BORG_PASSPHRASE_FD`
is the selected source, backup cycles and `get-key` are rejected before the first step because they
need credentials for more than one Borg process. Use `BORG_PASSCOMMAND` for these operations.

For a new encrypted repository, Borg also supports `BORG_NEW_PASSPHRASE` to set the initial
passphrase. To deliberately initialize an unencrypted repository, set `BORG_ENCRYPTION=none`. The
default remains `repokey-blake2`, including when the passphrase source is unset or empty. See Borg's
[environment variables reference](https://borgbackup.readthedocs.io/en/1.4.0/usage/general.html#environment-variables).

## Key export

Export the repository key to a new file with mode `0600` after verifying access to the repository:

```bash
borg-backup -c /etc/borg-backup.conf get-key 'repository key.export'
```

The destination is required and must be new. The export contains the raw Borg key. Save it to a
secure location and store the passphrase separately. This replaces the report produced by the
optional-path `get-key` command in v1.1.0.

### Recover a key from a v1.1.0 report

Older reports contain both the key and a plaintext passphrase. Treat the entire report as a secret.
Work in a private directory and retain the original report until recovery is verified. Only extract
the complete `BORG_KEY` block, bounded by the report's separator line:

```bash
# Extract the key block from a legacy report.
(
  umask 077
  set -o noclobber
  awk '
    /^BORG_KEY [0-9a-f]+$/ && length($2) == 64 && !started {
      started = 1; key = $0 "\n"; next
    }
    started && /^-+$/ && lines { complete = 1; exit }
    started && /^[A-Za-z0-9+\/=]+$/ { key = key $0 "\n"; lines++; next }
    started { exit 1 }
    END { if (!complete) exit 1; printf "%s", key }
  ' legacy-report.txt > recovered-key.export
)
```

Use a separate, empty Borg base directory when verifying recovery. Set `BORG_REPO` to the known
repository location and use the recovered key or a new `get-key` export. Enter the passphrase
separately when Borg prompts for it. Verify the passphrase with `borg info`, then restore a known
file and compare its content before relying on the recovered key.

```bash
(
  unset BORG_CONFIG_DIR BORG_CACHE_DIR BORG_SECURITY_DIR BORG_KEYS_DIR BORG_KEY_FILE
  unset BORG_PASSPHRASE BORG_PASSCOMMAND BORG_PASSPHRASE_FD
  umask 077
  BORG_BASE_DIR="$PWD/recovery"
  export BORG_BASE_DIR
  mkdir -- "$BORG_BASE_DIR" &&
    borg key import "$BORG_REPO" recovered-key.export &&
    borg info "$BORG_REPO"
)
```

## Command targets and arguments

`list` and `info` without an archive list or describe the configured repository. Use a name or
`::name` to select an archive. Archive names containing carriage returns or line feeds are rejected.
`extract` requires an archive and accepts optional paths and patterns.
`with-lock :: program argument ...` passes the program's arguments directly to Borg.

Options on the command line that take values use `--option=value`. Place `--` before source or
restore paths beginning with `-`. `create` archives the configured `BORG_PATHS` followed by paths on
the command line. Use `-` for stdin content or `--paths-from-stdin` for a list of source paths. The
wrapper uses the configured repository for all repository operations.

## Configuration reference

Configuration is trusted Bash code, read once per invocation. Selection order is the `-c FILE`
option, the `BORG_CONFIG_FILE` environment variable, then `/etc/borg-backup.conf`. If the default
file is absent, configuration can come entirely from the environment. The repository location is
required. The packaged default is readable only by root. Use `-c FILE` for a private user
configuration. The selected configuration path is preserved exactly, including trailing newlines.

| Setting                                                     | Default or purpose                                                                  |
| ----------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| `BORG_REPO`                                                 | Required repository location.                                                       |
| `BORG_CONFIG_FILE`                                          | `/etc/borg-backup.conf`                                                             |
| `BORG_PASSPHRASE`, `BORG_PASSCOMMAND`, `BORG_PASSPHRASE_FD` | Borg's credential sources in precedence order.                                      |
| `BORG_ENCRYPTION`                                           | `repokey-blake2` for `init`.                                                        |
| `BORG_COMPRESSION`                                          | `lz4` for `create` and `recreate`.                                                  |
| `BORG_ARCHIVE_NAME`                                         | `{now:%Y-%m-%dT%H:%M:%S}`                                                           |
| `BORG_PATHS`                                                | Empty Bash array of create sources.                                                 |
| `BORG_OPTIONS_CREATE`                                       | Empty Bash array of create options.                                                 |
| `BORG_OPTIONS_PRUNE`                                        | Empty Bash array of additional prune options and optional explicit retention rules. |
| `BORG_OPTIONS_RECREATE`                                     | Empty Bash array of recreate options.                                               |
| `BORG_KEEP_WITHIN`                                          | Unset. An interval replacing generated periodic rules.                              |
| `BORG_KEEP_HOURLY`                                          | 168 hourly backups.                                                                 |
| `BORG_KEEP_DAILY`                                           | 30 daily backups.                                                                   |
| `BORG_KEEP_WEEKLY`                                          | 52 weekly backups.                                                                  |
| `BORG_KEEP_MONTHLY`                                         | 24 monthly backups.                                                                 |
| `BORG_KEEP_YEARLY`                                          | 5 yearly backups.                                                                   |
| `BORG_BASE_DIR`                                             | Borg's default base directory unless set.                                           |
| `BORG_CONFIG_DIR`                                           | `$BORG_BASE_DIR/config` if a base is set, otherwise Borg's default.                 |
| `BORG_CACHE_DIR`                                            | `$BORG_BASE_DIR/cache` if a base is set, otherwise Borg's default.                  |
| `BORG_SECURITY_DIR`                                         | `$BORG_BASE_DIR/security` if a base is set, otherwise Borg's default.               |
| `BORG_KEYS_DIR`                                             | `$BORG_BASE_DIR/keys` if a base is set, otherwise Borg's default.                   |
| `BORG_LOG_DIR`                                              | `$BORG_BASE_DIR/logs` if a base is set, otherwise local logging is disabled.        |
| `BORG_LOG_FILE`                                             | Timestamp and command name, within the log directory.                               |

Borg settings passed through when set in the configuration file include `BORG_KEY_FILE`,
`BORG_NEW_PASSPHRASE`, `BORG_RSH`, `BORG_REMOTE_PATH`, `BORG_HOSTNAME_IS_UNIQUE`,
`BORG_LOGGING_CONF`, `BORG_EXIT_CODES`, `BORG_FILES_CACHE_TTL`, `TMPDIR` and the Borg confirmation
variables for check, recreate, relocated and unencrypted repositories. Automatic confirmation for
`delete` is rejected. Other Borg environment settings must be explicitly exported from the
configuration. See [Borg 1.4 usage](https://borgbackup.readthedocs.io/en/1.4.0/usage/general.html).

Define Bash arrays in the configuration file for `BORG_PATHS` and all `BORG_OPTIONS_*` settings.
Environment variables carry scalar strings. A scalar is one argument, including any spaces. Arrays
retain spaces and wildcard characters within each argument.

## Retention rules

For operations containing `prune`, the wrapper generates these rules when no explicit rules are
provided:

| Setting             | Default |
| ------------------- | ------- |
| `BORG_KEEP_HOURLY`  | 168     |
| `BORG_KEEP_DAILY`   | 30      |
| `BORG_KEEP_WEEKLY`  | 52      |
| `BORG_KEEP_MONTHLY` | 24      |
| `BORG_KEEP_YEARLY`  | 5       |

These rules count archives selected across the corresponding time buckets. For example,
`BORG_KEEP_DAILY=7` keeps daily archives from up to seven days with backups. Setting
`BORG_KEEP_WITHIN=30d` replaces all generated rules and keeps every archive created within the last
30 days. This period has no default and must be positive when set. An explicit count of zero
disables that periodic rule, and at least one retention rule must remain active.

To provide your own rules, put `--keep-*` options in `BORG_OPTIONS_PRUNE` or on the command line for
a standalone `prune`. Only those rules are sent to Borg in this mode. Full long options accept
`--keep-daily=7` or `--keep-daily 7`; short aliases take a separate value. Remove explicit
`BORG_KEEP_*` settings when supplying manual rules. Conflicting, duplicate and empty rules are
rejected before the backup cycle starts. Older versions added the generated defaults to manual
rules; review the new behavior with `prune --dry-run`.

### Retention in a shared repository

By default, `prune` considers every archive in the configured repository. For a shared repository,
make the archive name and retention filter specific to each backup job. Use at most one filter
(`--prefix`/`-P` or `--glob-archives`/`-a`) across configuration and command-line options. For
example, a website backup configuration can use the following settings.

```bash
BORG_ARCHIVE_NAME='{hostname}-www-{now:%Y-%m-%dT%H:%M:%S}'
BORG_OPTIONS_PRUNE=('--glob-archives={hostname}-www-*')
```

A database backup on the same host can use a separate configuration with its own prefix.

```bash
BORG_ARCHIVE_NAME='{hostname}-db-{now:%Y-%m-%dT%H:%M:%S}'
BORG_OPTIONS_PRUNE=('--glob-archives={hostname}-db-*')
```

Choose unique job identifiers and non-overlapping filters. Configure a filter for each job even when
its archive name includes a prefix. Before changing archive names or retention settings, inspect the
names already stored in the repository and review the dry run for each job.

```bash
borg-backup -c www.conf list --short
borg-backup -c www.conf prune --dry-run
```

Older archive names may lack a job identifier. Identify which job owns each older archive first. For
example, if archives using the previous `{hostname}-{now:...}` naming convention are verified to
belong to the website backup, make a private copy of its configuration called `legacy-www.conf` and
set the filter for the old names.

```bash
BORG_OPTIONS_PRUNE=('--glob-archives={hostname}-20??-??-??T*')
```

Review the older series separately before applying its retention policy.

```bash
borg-backup -c legacy-www.conf prune --dry-run
```

## Output and logs

Borg's stdout and stderr are passed through to the caller. Wrapper diagnostics use stderr. The
optional local wrapper log contains the operation summary (command, version, times and exit status).
Capture Borg's complete diagnostics separately when needed.

```bash
borg-backup -c /etc/borg-backup.conf create 2> backup.stderr
```

Set `BORG_LOG_DIR` to place summaries in a chosen directory. Otherwise, when `BORG_BASE_DIR` is set,
summaries are stored under its `logs` directory. When neither variable is set, summaries appear on
stderr only. `BORG_LOG_FILE` selects a plain filename within that directory. The default is a
timestamp and command name. Summaries are appended synchronously, including repeated runs with the
same filename. New log directories use mode `0700` and log files use mode `0600`.

An inaccessible log destination stops the operation before Borg runs. If writing the summary fails
after a successful operation, the wrapper reports that separately and returns a nonzero status. If
Borg also failed, its exit status is preserved.

## Migrating from v1.1.0

BorgBackup Wrapper 2.0.0 changes several command-line and configuration contracts. Review existing
backup jobs, installation automation and recovery procedures before upgrading from v1.1.0.

- **Delete.** Specify exactly one archive name or `::name`. Use `--dry-run`, `--list` and
  `--verbose` to inspect the operation. Repository deletion, bulk selectors and `--force` are
  unsupported.
- **Streams and logs.** Borg receives stdin data unchanged, and stdout contains its data. Capture
  stderr separately for diagnostics. Local wrapper logs contain private, appended summaries. Set
  `BORG_LOG_FILE` to a plain filename within the log directory.
- **Key export.** `get-key` requires a new destination file. The result is a raw Borg key export
  with mode `0600`. Keep the passphrase separately and use the recovery instructions above for
  legacy reports.
- **Recreate.** Specify an archive or explicit `::` for all archives. Move intentionally selected
  filters to `BORG_OPTIONS_RECREATE`. Existing `create` exclusions no longer apply.
- **Retention.** `BORG_KEEP_WITHIN` is optional and replaces the generated period rules when set.
  Manual `--keep-*` rules replace the generated defaults and cannot be mixed with explicit
  `BORG_KEEP_*` variables. Use a positive `--keep-within` interval and at least one active keep
  rule. Keep at most one archive filter across configuration and CLI, and scope it to each job in a
  shared repository.
- **Configuration.** `-c`, `BORG_CONFIG_FILE` and the default configuration are checked in that
  order. An explicitly selected missing file is an error. The exact selected path is preserved,
  including trailing newlines. Configuration is evaluated once per invocation and the wrapper
  restores strict shell settings afterward.
- **Cycles.** CLI paths go only to `create`. Use `-n` or `--dry-run` to simulate creation and
  retention, while `check` runs normally. Any nonzero stage status or log summary failure stops the
  cycle. Create cycles require a nonempty `--paths-from-stdin` list. Use standalone `create` for
  intentional empty archives; stdin supplied as file content via `create -` may still be empty.
- **Archive targets.** `list` and `info` without a name use the configured repository. Supply a name
  or `::name` for an archive. `extract` requires an archive. Remove carriage returns and line feeds
  from archive names. Use attached option values and `--` before dash-prefixed paths.
- **Installation artifacts.** Starting with v2.0.0, the checksum is published as
  `borg-backup.sha256sum`. Update installation scripts to download
  `https://github.com/octivi/borg-backup-wrapper/releases/download/v2.0.0/borg-backup.sha256sum` and
  use that local filename when verifying the checksum. For Ansible, update `release_version` and
  `checksum` to use `sha256:{{ release_url }}/borg-backup.sha256sum`. The v1.1.0 artifacts use the
  original `borg-backup.sha256` filename.

Review the archive selection filters for each backup job, run standalone `prune --dry-run` with its
configuration, and perform a trial restore of the backed-up data before resuming automated
retention.

The wrapper v2.x series is the only supported series for security reports and fixes. Support for
v1.x and earlier versions has ended. For reporting instructions and response targets, see
[SECURITY.md](SECURITY.md).

## Releases

Prepare the release in a clean checkout of `main` with the `origin` remote. If your usual checkout
contains local notes (such as `.ai/`), use a separate clean clone and keep the notes in your usual
checkout.

1. Add the new version, date and release notes to the top of `CHANGELOG.md`. Use a stable version
   such as `2.0.0` and a heading of the form `## [2.0.0] - YYYY-MM-DD`. Add the link reference
   `[2.0.0]` pointing to `https://github.com/octivi/borg-backup-wrapper/releases/tag/v2.0.0`.
2. Install the development tools and run the test suite. Validate the changelog with
   `./scripts/release --check-changelog v2.0.0`.
3. Run `./scripts/release v2.0.0` to update the installation examples to the new version and
   `.sha256sum` filename, format the README and changelog using `scripts/prettify`, commit both
   files, and push the commit and annotated tag together.

The release script accepts staged or unstaged changelog changes. Commit or set aside all other edits
before running it. If formatting, committing, tagging or pushing fails, resolve the reported error
and rerun the same command with the same tag. The script reuses the already prepared release commit
and annotated tag when present.

The `--check-tag` and `--check-changelog` options perform local validation without making changes or
publishing anything.

The tag push starts the [Release workflow](.github/workflows/release.yml). It runs the
[Tests workflow](.github/workflows/tests.yml) on the tagged commit and checks the tag and changelog
using the same rules as the release script, including for tags pushed manually. Verify that it
creates a [GitHub release](https://github.com/octivi/borg-backup-wrapper/releases) with the prepared
release notes, `borg-backup`, `borg-backup-wrapper_<version>-1_all.deb`, and a `.sha256sum` file for
each artifact. The Debian package is built on Debian 13, versioned from the release tag and tested
on all four supported Debian and Ubuntu releases before publication.

## Recreate archives

`recreate` requires an archive name (`archive` or `::archive`) or an explicit `::` to process all
archives in the configured repository. First inspect the operation with a dry run:

```bash
borg-backup -c /etc/borg-backup.conf recreate --dry-run --list --verbose ::archive
borg-backup -c /etc/borg-backup.conf recreate ::archive
```

Recreate uses `BORG_COMPRESSION` with `--recompress=if-different`. This recompresses chunks using a
different algorithm. To change only the compression level, explicitly request `--recompress=always`.

Historical archives retain their contents by default. To intentionally apply filters, migrate the
chosen options into the separate `BORG_OPTIONS_RECREATE` array, which defaults to empty. Express
options that take values using `--option=value` in the configuration and on the command line. Paths
following the archive restrict the resulting contents. Review the dry run carefully before applying
filters; recreating with exclusions can permanently remove files from existing archives.

```bash
BORG_OPTIONS_RECREATE=("--exclude=path/to/cache")
```

## Alternatives

- [Borgmatic](https://github.com/borgmatic-collective/borgmatic)

## License

All content is provided under the terms of [The MIT License](LICENSE).
