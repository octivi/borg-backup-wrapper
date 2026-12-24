# Changelog

## [2.0.1] - 2026-12-24

### Added

- Install BorgBackup Wrapper with APT on Debian 12 and 13 and Ubuntu 24.04 and 26.04 LTS. The
  package uses the distribution's Borg 1.x and installs a root-only configuration file at
  `/etc/borg-backup.conf`. See the
  [Debian package instructions](https://github.com/octivi/borg-backup-wrapper/blob/v2.0.1/README.md#debian-package)
  before migrating from a manual installation.
  ([`c1af277`](https://github.com/octivi/borg-backup-wrapper/commit/c1af277b4af07840da5baec843281edcd9843665))
  (Marcin Engelmann)

## [2.0.0] - 2026-12-21

See the [migration guide](README.md#migrating-from-v110) before upgrading from v1.1.0.

### Changed

- **Breaking:** Restrict `delete` to a single explicit archive. Replace bulk or repository deletion
  commands with individual archive targets and supported inspection options such as `--dry-run`.
  ([`011eba5`](https://github.com/octivi/borg-backup-wrapper/commit/011eba5)) (Marcin Engelmann)
- **Breaking:** Require a new destination file for `get-key` and export the verified raw Borg key
  with private permissions. Pass a filename explicitly and store the passphrase separately.
  ([`8a2d75e`](https://github.com/octivi/borg-backup-wrapper/commit/8a2d75e)) (Marcin Engelmann)
- **Breaking:** Preserve Borg stdout and stdin and send diagnostics to stderr. Capture stderr
  separately and use private, append-only wrapper log summaries instead of the previous log format.
  ([`1702606`](https://github.com/octivi/borg-backup-wrapper/commit/1702606),
  [`7562112`](https://github.com/octivi/borg-backup-wrapper/commit/7562112),
  [`6ff9609`](https://github.com/octivi/borg-backup-wrapper/commit/6ff9609)) (Marcin Engelmann)
- **Breaking:** Require an explicit archive or `::` for `recreate`. Move deliberate historical
  filters to `BORG_OPTIONS_RECREATE` and review them with a dry run.
  ([`76ce795`](https://github.com/octivi/borg-backup-wrapper/commit/76ce795)) (Marcin Engelmann)
- **Breaking:** Isolate arguments for each backup cycle stage. Use source paths and `--dry-run` on
  the cycle command line and configure complete per-stage Borg options in Bash arrays.
  ([`b36dd42`](https://github.com/octivi/borg-backup-wrapper/commit/b36dd42)) (Marcin Engelmann)
- **Breaking:** Normalize command targets to the configured repository. Select archives with a name
  or `::name`, use attached option values and delimit dash-prefixed paths with `--`.
  ([`3862357`](https://github.com/octivi/borg-backup-wrapper/commit/3862357)) (Marcin Engelmann)
- **Breaking:** Use one source of retention rules. Remove explicit `BORG_KEEP_*` settings when
  supplying manual `--keep-*` options, and review the new defaults with `prune --dry-run`.
  ([`bc3f0f2`](https://github.com/octivi/borg-backup-wrapper/commit/bc3f0f2)) (Marcin Engelmann)
- **Breaking:** Publish the checksum as `borg-backup.sha256sum`. Update installer download URLs,
  local verification filenames and Ansible checksum URLs.
  ([`53d30a3`](https://github.com/octivi/borg-backup-wrapper/commit/53d30a3),
  [`65aa1cf`](https://github.com/octivi/borg-backup-wrapper/commit/65aa1cf)) (Marcin Engelmann)
- **Breaking:** Require a nonempty list for `--paths-from-stdin` before a create cycle can run
  retention. Use standalone `create` for intentional empty archives.
  ([`b45794e`](https://github.com/octivi/borg-backup-wrapper/commit/b45794e)) (Marcin Engelmann)
- **Breaking:** Validate retention before the cycle starts. Keep at least one active rule, use a
  positive keep-within interval and specify at most one archive filter across configuration and CLI.
  ([`794977f`](https://github.com/octivi/borg-backup-wrapper/commit/794977f)) (Marcin Engelmann)
- Default to progress output on terminals for supported operations, including `compact`, and honor
  explicit progress and logging options.
  ([`75f11f9`](https://github.com/octivi/borg-backup-wrapper/commit/75f11f9),
  [`b90b1de`](https://github.com/octivi/borg-backup-wrapper/commit/b90b1de)) (Marcin Engelmann)
- Validate the Borg 1.x version before accessing a repository and clarify compatibility and command
  help. ([`d3bf9ee`](https://github.com/octivi/borg-backup-wrapper/commit/d3bf9ee),
  [`6cfde00`](https://github.com/octivi/borg-backup-wrapper/commit/6cfde00)) (Marcin Engelmann)
- Prepare and resume release commits and annotated tags, push both atomically, validate the
  changelog and run functional checks before publication.
  ([`65aa1cf`](https://github.com/octivi/borg-backup-wrapper/commit/65aa1cf),
  [`53d30a3`](https://github.com/octivi/borg-backup-wrapper/commit/53d30a3),
  [`f329c0f`](https://github.com/octivi/borg-backup-wrapper/commit/f329c0f)) (Marcin Engelmann)

### Added

- Support Borg passphrase sources `BORG_PASSCOMMAND` and `BORG_PASSPHRASE_FD`, with descriptor use
  limited to single Borg operations. Pass through `BORG_NEW_PASSPHRASE` for initialization.
  ([`14f6ed4`](https://github.com/octivi/borg-backup-wrapper/commit/14f6ed4)) (Marcin Engelmann)
- Add verified backup and key recovery examples and guidance for safely retaining archives in shared
  repositories. ([`faa96b6`](https://github.com/octivi/borg-backup-wrapper/commit/faa96b6),
  [`654df77`](https://github.com/octivi/borg-backup-wrapper/commit/654df77),
  [`58891de`](https://github.com/octivi/borg-backup-wrapper/commit/58891de),
  [`6cfde00`](https://github.com/octivi/borg-backup-wrapper/commit/6cfde00)) (Marcin Engelmann)

### Removed

- **Breaking:** End security support for wrapper v1.x and earlier releases. Migrate to v2.x for
  security reports and fixes.
  ([`822456a`](https://github.com/octivi/borg-backup-wrapper/commit/822456a)) (Marcin Engelmann)

### Fixed

- Preserve exact configuration paths and reject archive targets containing carriage returns or line
  feeds before archive operations.
  ([`422b7c0`](https://github.com/octivi/borg-backup-wrapper/commit/422b7c0)) (Marcin Engelmann)
- Stop backup cycles on the first failure or warning, including a failed log summary, even when
  configuration disables strict shell settings.
  ([`b4cca28`](https://github.com/octivi/borg-backup-wrapper/commit/b4cca28)) (Marcin Engelmann)
- Load the selected configuration once per invocation and preserve sparse arrays, archive name
  templates and supported Borg settings.
  ([`5ff1952`](https://github.com/octivi/borg-backup-wrapper/commit/5ff1952),
  [`1f2696e`](https://github.com/octivi/borg-backup-wrapper/commit/1f2696e),
  [`338c5a2`](https://github.com/octivi/borg-backup-wrapper/commit/338c5a2),
  [`fbbb032`](https://github.com/octivi/borg-backup-wrapper/commit/fbbb032)) (Marcin Engelmann)
- Keep credentials out of wrapper diagnostics and limit cleanup during failed key exports to the
  private temporary directory.
  ([`f5a4e45`](https://github.com/octivi/borg-backup-wrapper/commit/f5a4e45),
  [`e09f267`](https://github.com/octivi/borg-backup-wrapper/commit/e09f267)) (Marcin Engelmann)
- Preserve the installation command block in generated release notes.
  ([`19b5d3e`](https://github.com/octivi/borg-backup-wrapper/commit/19b5d3e),
  [`53d30a3`](https://github.com/octivi/borg-backup-wrapper/commit/53d30a3)) (Marcin Engelmann)

## [1.1.0] - 2026-02-19

### Changed

- Embed Octivi Bash Boilerplate directly in the wrapper to simplify distribution and keep runtime
  helpers available without external sourcing
  ([`1c91fe7`](https://github.com/octivi/borg-backup-wrapper/commit/1c91fe7)) (Marcin Engelmann)

### Added

- Add support for overriding the OBB library path via `OBB_LIB_PATH`
  ([`08606ff`](https://github.com/octivi/borg-backup-wrapper/commit/08606ff)) (Marcin Engelmann)

### Fixed

- Handle strict-mode failures without skipping exit reporting
  ([`94a161d`](https://github.com/octivi/borg-backup-wrapper/commit/94a161d)) (Marcin Engelmann)
- Show `usage()` output even when `borg` is not available in the environment
  ([`d525868`](https://github.com/octivi/borg-backup-wrapper/commit/d525868)) (Marcin Engelmann)

## [1.0.0] - 2025-12-16

### Added

- Add the initial `borg-backup-wrapper` release
  ([`b78d8cb`](https://github.com/octivi/borg-backup-wrapper/commit/b78d8cb)) (Marcin Engelmann)

### Fixed

- Fix `recreate` behavior so it supports compression selection, does not require extra positional
  arguments, and reuses `create` command options correctly
  ([`0ee9f17`](https://github.com/octivi/borg-backup-wrapper/commit/0ee9f17),
  [`0d93e76`](https://github.com/octivi/borg-backup-wrapper/commit/0d93e76),
  [`f39c6b9`](https://github.com/octivi/borg-backup-wrapper/commit/f39c6b9)) (Marcin Engelmann)

[2.0.1]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v2.0.1
[2.0.0]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v2.0.0
[1.1.0]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v1.1.0
[1.0.0]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v1.0.0
