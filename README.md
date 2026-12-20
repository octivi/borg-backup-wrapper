# BorgBackup Wrapper

[![GitHub Releases](https://img.shields.io/github/v/release/octivi/borg-backup-wrapper?sort=semver)](https://github.com/octivi/borg-backup-wrapper/releases)
[![License: MIT](https://img.shields.io/github/license/octivi/borg-backup-wrapper)](https://choosealicense.com/licenses/mit/)
[![Conventional Commits](https://img.shields.io/badge/Conventional%20Commits-1.0.0-yellow.svg)](https://conventionalcommits.org/)
[![Semantic Versioning](https://img.shields.io/badge/SemVer-2.0.0-blue)](https://semver.org/spec/v2.0.0.html)

`borg-backup-wrapper` is a wrapper around the deduplicating archiver [BorgBackup](https://www.borgbackup.org/)
that streamlines everyday tasks across multiple repositories.

BorgBackup is an excellent archiver offering deduplication, compression, and encryption.

## Requirements

- Bash 4.4 or newer.
- `borg` installed and available in `PATH`.
- [Octivi Bash Boilerplate (OBB)](https://github.com/octivi/bash-boilerplate) is embedded in the `borg-backup` script, so no separate OBB installation is required.

## Developer tools

Install the pinned development tools with [mise](https://mise.jdx.dev/).

```bash
mise install
mise exec -- borg --version
```

The installed wrapper uses `borg` from `PATH` and has no runtime dependency on mise.

Run the same checks as GitHub Actions before committing changes:

```bash
mise exec -- ./tests/test_shell
mise exec -- ./tests/test_yaml
mise exec -- ./tests/run
```

The full functional suite requires Borg and runs integration tests in private temporary local
repositories. For mock-based tests alone, use `mise exec -- ./tests/run --unit`. CI runs the full
suite for branch pushes, pull requests and release workflows.

### Maintenance automation

Dependabot proposes weekly GitHub Actions updates. The weekly mise upgrade workflow proposes changes
to `mise.toml`, keeping Borg pinned to the latest available patch release in the supported 1.4.x
series. The annual copyright workflow updates header years. Both maintenance workflows can be
started manually and require `contents: write` and `pull-requests: write` to open their automated
pull requests. Enable **Allow GitHub Actions to create and approve pull requests** in the repository
Actions settings.

## Install

These installation examples download the published release. The remaining
sections document the current development tree. Downloading and checking the
checksum from the same release detects download corruption.

### Manual

```bash
release_version=1.1.0
release_url="https://github.com/octivi/borg-backup-wrapper/releases/download/v${release_version}"

curl -fsSLo borg-backup "${release_url}/borg-backup" \
  && curl -fsSLo borg-backup.sha256 "${release_url}/borg-backup.sha256" \
  && actual_checksum=$(sha256sum -- borg-backup) \
  && printf '%s\n' "${actual_checksum}" | cmp -s - borg-backup.sha256 \
  && sudo install -m 0755 borg-backup /usr/local/bin/borg-backup \
  || { echo "Download or installation failed." >&2; exit 1; }
```

### Ansible

```yaml
- name: 'Install Borg Backup Wrapper'
  vars:
    release_version: 1.1.0
    release_url: 'https://github.com/octivi/borg-backup-wrapper/releases/download/v{{ release_version }}'
  ansible.builtin.get_url:
    url: '{{ release_url }}/borg-backup'
    dest: '/usr/local/bin/borg-backup'
    owner: 'root'
    group: 'root'
    mode: '0755'
    checksum: 'sha256:{{ release_url }}/borg-backup.sha256'
  register: '__borg_backup_wrapper_download'
  until: __borg_backup_wrapper_download is succeeded
  retries: 5
  delay: 2
```

## Quick start

Example `borg-backup` configuration file:

```bash
# /etc/borg-backup.conf
BORG_REPO="ssh://backup@example.com:22/./repo-hostname"
BORG_PASSPHRASE="replace-with-a-strong-passphrase"

BORG_BASE_DIR="/var/lib/borg-backup"
BORG_ARCHIVE_NAME="{hostname}-{now:%Y-%m-%dT%H:%M:%S}"
BORG_COMPRESSION="zstd,6"

BORG_KEEP_YEARLY=5
BORG_KEEP_MONTHLY=24
BORG_KEEP_WEEKLY=52
BORG_KEEP_DAILY=30
BORG_KEEP_HOURLY=168

BORG_PATHS=(
  "/etc"
  "/home"
  "/var/www"
)

BORG_OPTIONS_CREATE=(
  "--one-file-system"
  "--exclude=/proc"
  "--exclude=/sys"
  "--exclude=/dev"
  "--exclude=/run"
  "--exclude=/tmp"
)
```

Initialize a repository, then run a normal backup cycle:

```bash
sudo borg-backup -c /etc/borg-backup.conf init
sudo borg-backup -c /etc/borg-backup.conf create+prune+check
```

## Key export

Export the repository key to a new file with mode `0600` after verifying access to the repository:

```bash
borg-backup -c /etc/borg-backup.conf get-key 'repository key.export'
```

The destination is required and must be new. The export contains the raw Borg key. Save it to a
secure location and store the passphrase separately. This replaces the report produced by the
optional-path `get-key` command in v1.1.0.

## Output and logs

Borg's stdout and stderr are passed through to the caller. Wrapper diagnostics use stderr.
The optional local wrapper log contains the operation summary (command, version, times and
exit status). Capture Borg's complete diagnostics separately when needed.

```bash
borg-backup -c /etc/borg-backup.conf create 2> backup.stderr
```

## Alternatives

- [Borgmatic](https://github.com/borgmatic-collective/borgmatic)

## License

All content is provided under the terms of [The MIT License](LICENSE).
