# shellcheck shell=bash
# Variables are supplied by tests/run and the shared helpers.
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-FileContributor: Marcin Engelmann <mengelmann@octivi.com>
# SPDX-License-Identifier: MIT
#
# Part of BorgBackup Wrapper (https://github.com/octivi/borg-backup-wrapper)
# Maintained by Octivi's DevOps team (https://octivi.com/devops)

# Keep the release tests independent of all user Git settings and remotes.
release_env() {
  env -i "HOME=${TEST_DIR}/home" PATH="${PATH}" LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 "$@"
}

release_capture() {
  run_capture release_env ./scripts/release "$@"
}

init_release_test_repository() {
  local root="${1}"
  mkdir -p -- "${root}/checkout" "${TEST_DIR}/home"
  release_env git init --quiet --initial-branch=main --bare "${root}/origin.git"
  cd -- "${root}/checkout"
  release_env git init --quiet --initial-branch=main
  release_env git config user.name 'Release Test'
  release_env git config user.email 'release@example.invalid'
  release_env git remote add origin "${root}/origin.git"
  mkdir scripts
  cp -- "${__my_dir}/../scripts/"{release,prettify} scripts/
  cp -- "${__my_dir}/../README.md" "${__my_dir}/../.prettierrc.yml" "${WRAPPER}" .
  printf '# Changelog\n' > CHANGELOG.md
  release_env git add .
  release_env git commit --quiet -m 'Initial commit'
  release_env git push --quiet origin main
}

release_repository_state() {
  release_env git rev-parse HEAD
  release_env git show-ref
  release_env git ls-files --stage
  release_env git diff --binary
  release_env git status --porcelain --untracked-files=all
  release_env git ls-remote origin
}

test_stable_release_tags() {
  local tmp="${TEST_DIR}" tag='' before='' after=''
  local -a invalid_tags=(v01.02.03 v01.2.3 v1.02.3 v1.2.03 v1.2.3-rc.1
    v1.2.3-rc.1+build.2 v1.2.3+build.2 1.2.3 V1.2.3 v1.2 v1.2.3.4 $'v1.2.3\n')
  (
    init_release_test_repository "${tmp}"
    before=$(set -e; release_repository_state)
    release_capture --help
    assert_status 0
    assert_contains "${TEST_DIR}/stdout" 'push main and its annotated tag'
    release_capture --help v1.2.3
    assert_status 2
    for tag in "${invalid_tags[@]}"; do
      release_capture --check-tag "${tag}"
      assert_status 2
      assert_contains "${TEST_DIR}/stderr" 'stable vX.Y.Z'
      release_capture --check-changelog "${tag}"
      assert_status 2
      assert_contains "${TEST_DIR}/stderr" 'stable vX.Y.Z'
    done
    release_capture v1.2.3-rc.1
    assert_status 2
    assert_contains "${TEST_DIR}/stderr" 'stable vX.Y.Z'
    for tag in v0.0.0 v1.2.3 v10.20.30; do
      release_capture --check-tag "${tag}"
      assert_status 0
    done
    after=$(set -e; release_repository_state)
    assert_equal "${after}" "${before}"
  )
}

test_invalid_release_changelogs() {
  local tmp="${TEST_DIR}" entry='' previous='' reference='' invalid_case='' notes='' links=''
  entry=$'## [1.2.3] - 2026-12-18\n\n- Fix a bug.\n'
  previous=$'## [1.2.2] - 2026-12-17\n\n- Previous release.\n'
  reference='[1.2.3]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v1.2.3'
  (
    init_release_test_repository "${tmp}"
    for invalid_case in missing-entry duplicate-entry duplicate-alternate-heading wrong-first-entry \
      missing-date malformed-date invalid-calendar-date empty-notes only-heading-and-reference \
      duplicate-tab-heading duplicate-indented-heading wrong-first-heading-format \
      only-comment only-multiline-comment category-and-comment multiple-comments \
      empty-list-markers empty-list-marker-with-comment notes-in-next-section \
      missing-reference hidden-reference wrong-reference foreign-reference duplicate-reference missing-file; do
      notes="${entry}"
      links="${reference}"
      case "${invalid_case}" in
        missing-entry) notes="${previous}" ;;
        duplicate-entry) notes+=$'\n'"${entry}" ;;
        duplicate-alternate-heading) notes+=$'\n'"${entry/\[1.2.3\]/v1.2.3}" ;;
        wrong-first-entry) notes="${previous}"$'\n'"${entry}" ;;
        missing-date) notes="${entry/ - 2026-12-18/}" ;;
        malformed-date) notes="${entry/2026-12-18/2026-2-3}" ;;
        invalid-calendar-date) notes="${entry/2026-12-18/2026-02-30}" ;;
        empty-notes) notes=$'## [1.2.3] - 2026-12-18\n\n  \n\n'"${previous}" ;;
        only-heading-and-reference) notes=$'## [1.2.3] - 2026-12-18\n\n### Fixed\n' ;;
        duplicate-tab-heading) notes+=$'\n'"${entry/\#\# /$'##\t'}" ;;
        duplicate-indented-heading) notes+=$'\n'"${entry/\#\# /  ##  }" ;;
        wrong-first-heading-format) notes="${entry/\#\# /$'##\t'}" ;;
        only-comment) notes=$'## [1.2.3] - 2026-12-18\n\n<!-- TODO -->\n' ;;
        only-multiline-comment) notes=$'## [1.2.3] - 2026-12-18\n\n<!-- TODO\n- Fix a bug.\n-->\n' ;;
        category-and-comment) notes=$'## [1.2.3] - 2026-12-18\n\n### Fixed\n\n<!-- TODO -->\n' ;;
        multiple-comments) notes=$'## [1.2.3] - 2026-12-18\n\n<!-- TODO --> <!-- More notes -->\n' ;;
        empty-list-markers) notes=$'## [1.2.3] - 2026-12-18\n\n-\n+\n*\n1.\n2)\n' ;;
        empty-list-marker-with-comment) notes=$'## [1.2.3] - 2026-12-18\n\n- <!-- TODO -->\n' ;;
        notes-in-next-section) notes=$'## [1.2.3] - 2026-12-18\n\n'"${previous/\#\# /$'##\t'}" ;;
        missing-reference) links='' ;;
        hidden-reference) links=$'<!--\n'"${reference}"$'\n-->' ;;
        foreign-reference) links="${reference/borg-backup-wrapper/unfbackup}" ;;
        wrong-reference) links="${reference/%v1.2.3/v1.2.2}" ;;
        duplicate-reference) links+=$'\n'"${reference}" ;;
        missing-file) ;;
        *) fail "Unknown invalid changelog case: ${invalid_case}" ;;
      esac
      printf '# Changelog\n\n%s\n%s\n' "${notes}" "${links}" > CHANGELOG.md
      if [[ ${invalid_case} == missing-file ]]; then
        rm -- CHANGELOG.md
      else
        cp -- CHANGELOG.md "${tmp}/expected-invalid-changelog"
      fi
      release_capture --check-changelog v1.2.3
      assert_status 1
      assert_equal "$(<"${TEST_DIR}/stdout")" ''
      assert_contains "${TEST_DIR}/stderr" 'CHANGELOG.md'
      if [[ ${invalid_case} == missing-file ]]; then
        [[ ! -e CHANGELOG.md && ! -L CHANGELOG.md ]] || fail 'Changelog created during check'
      else
        cmp -s -- CHANGELOG.md "${tmp}/expected-invalid-changelog" || fail 'Changelog changed during check'
      fi
      # Exercise the full release once for each validation failure, with no staged notes.
      case "${invalid_case}" in
        duplicate-entry) assert_release_refused 'exactly one entry' ;;
        wrong-first-entry) assert_release_refused 'must start with' ;;
        invalid-calendar-date) assert_release_refused 'Invalid release date' ;;
        only-comment) assert_release_refused 'has no release notes' ;;
        hidden-reference) assert_release_refused 'link reference' ;;
        missing-file) assert_release_refused 'must be a regular file' ;;
        *) ;;
      esac
    done
  )
}

prepare_release_fixture() {
  init_release_test_repository "${1}"
  cat > CHANGELOG.md <<'NOTES'
# Changelog

## [1.2.3] - 2026-12-18

### Fixed

<!-- Internal note
## [1.2.3]
[1.2.3]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v1.2.3
-->
- <!-- Issue context -->Fix a bug.<!-- More context -->

## [1.2.2] - 2026-12-17

- Previous release.

[1.2.3]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v1.2.3
[1.2.2]: https://github.com/octivi/borg-backup-wrapper/releases/tag/v1.2.2
NOTES
  # Keep the expected release contents outside the working tree.
  ./scripts/prettify CHANGELOG.md > /dev/null
  cp -- CHANGELOG.md "${1}/expected-changelog"
  # pipefail also propagates a failed sed.
  # shellcheck disable=SC2312
  sed -E -e '/^release_tag=/s/=.*/=v1.2.3/' \
    -e '/^release_version=/s/=.*/=1.2.3/' \
    -e '/^    release_version:/s/: .*/: 1.2.3/' \
    -e '/^  && curl -fsSLo borg-backup\.sha256 /s/borg-backup\.sha256/borg-backup.sha256sum/g' \
    -e '/^  && printf .* cmp -s - borg-backup\.sha256 /s/borg-backup\.sha256/borg-backup.sha256sum/' \
    -e '/^    checksum: /s/borg-backup\.sha256([^[:alnum:]]|$)/borg-backup.sha256sum\1/' \
    README.md | prettier --stdin-filepath README.md > "${1}/expected-readme"
}

assert_release_refused() {
  local before actual message
  before=$(set -e; release_repository_state)
  release_capture v1.2.3
  assert_status 1
  assert_equal "$(<"${TEST_DIR}/stdout")" ''
  for message in "$@"; do
    assert_contains "${TEST_DIR}/stderr" "${message}"
  done
  actual=$(set -e; release_repository_state)
  assert_equal "${actual}" "${before}"
  [[ ! -e .git/borg-backup-wrapper-release.lock ]] || fail 'Release lock was not removed'
}

assert_release_published() {
  local root="${1}" commit tag_object actual
  release_capture v1.2.3
  assert_status 0
  commit=$(set -e; release_env git rev-parse HEAD)
  tag_object=$(set -e; release_env git rev-parse 'v1.2.3^{tag}')
  actual=$(set -e; release_env git rev-parse 'v1.2.3^{commit}')
  assert_equal "${actual}" "${commit}"
  actual=$(set -e; release_env git --git-dir "${root}/origin.git" rev-parse main)
  assert_equal "${actual}" "${commit}"
  actual=$(set -e; release_env git --git-dir "${root}/origin.git" rev-parse v1.2.3)
  assert_equal "${actual}" "${tag_object}"
  release_env git show v1.2.3:CHANGELOG.md > "${TEST_DIR}/published-changelog"
  cmp -s -- "${TEST_DIR}/published-changelog" "${root}/expected-changelog" || fail 'Published changelog differs'
  release_env git show v1.2.3:README.md > "${TEST_DIR}/published-readme"
  cmp -s -- "${TEST_DIR}/published-readme" "${root}/expected-readme" || fail 'Published README differs'
  actual=$(set -e; release_env git status --porcelain --untracked-files=all)
  assert_equal "${actual}" ''
  actual=$(set -e; release_env git show -s --format=%s HEAD)
  assert_equal "${actual}" 'chore: release v1.2.3'
  actual=$(set -e; release_env git diff-tree --name-only --no-commit-id -r HEAD -- . ':(exclude)README.md' ':(exclude)CHANGELOG.md')
  assert_equal "${actual}" ''
  assert_contains README.md 'release_tag=v1.2.3'
  assert_contains README.md 'borg-backup.sha256sum'
  assert_contains README.md 'checksum: "sha256:{{ release_url }}/borg-backup.sha256sum"'
}

test_valid_release_changelog() {
  local root mode before actual
  for mode in unstaged staged committed; do
    root="${TEST_DIR}/${mode}"
    prepare_release_fixture "${root}"
    case "${mode}" in
      unstaged) ;;
      staged) release_env git add CHANGELOG.md ;;
      committed) release_env git add CHANGELOG.md; release_env git commit --quiet -m 'Prepare release notes' ;;
      *) fail "Unknown changelog mode: ${mode}" ;;
    esac
    assert_release_published "${root}"
  done
  release_env git checkout --quiet --detach v1.2.3
  before=$(set -e; release_repository_state)
  release_capture --check-changelog v1.2.3
  assert_status 0
  assert_equal "$(<"${TEST_DIR}/stdout")" ''
  assert_equal "$(<"${TEST_DIR}/stderr")" ''
  actual=$(set -e; release_repository_state)
  assert_equal "${actual}" "${before}"
  assert_release_refused 'Check out main first'
}

prepare_partial_changelog() {
  local root="${1}" actual
  sed 's/Fix a bug./Staging-only text./' "${root}/expected-changelog" > CHANGELOG.md
  release_env git add CHANGELOG.md
  cp -- "${root}/expected-changelog" CHANGELOG.md
  actual=$(set -e; release_env git status --short -- CHANGELOG.md)
  assert_equal "${actual}" 'MM CHANGELOG.md'
  release_env git show :CHANGELOG.md > "${root}/staged-changelog"
}

assert_partial_changelog_refused() {
  local root="${1}"
  assert_release_refused 'git diff --cached -- CHANGELOG.md' 'git diff -- CHANGELOG.md'
  release_env git show :CHANGELOG.md > "${TEST_DIR}/actual-staged-changelog"
  cmp -s -- "${TEST_DIR}/actual-staged-changelog" "${root}/staged-changelog" || fail 'Staged changelog changed'
  cmp -s -- CHANGELOG.md "${root}/expected-changelog" || fail 'Working changelog changed'
}

test_partially_staged_changelog() {
  local root="${TEST_DIR}" original_head actual
  prepare_release_fixture "${root}"
  # Restore the worktree to the committed notes while keeping different staged notes.
  release_env git add CHANGELOG.md
  release_env git commit --quiet -m 'Prepare release notes'
  original_head=$(set -e; release_env git rev-parse HEAD)
  prepare_partial_changelog "${root}"
  assert_partial_changelog_refused "${root}"
  release_env git add CHANGELOG.md
  assert_release_published "${root}"
  actual=$(set -e; release_env git rev-parse HEAD^)
  assert_equal "${actual}" "${original_head}"
}

test_release_pending_readme() {
  local root="${TEST_DIR}"
  prepare_release_fixture "${root}"
  printf '\nUnrelated changes.\n' >> README.md
  assert_release_refused README.md
  cp -- "${root}/expected-readme" README.md
  release_env git add README.md
  assert_release_refused 'staged changes to README.md'
  release_env git restore --staged README.md
  chmod +x README.md
  assert_release_refused README.md
  chmod -x README.md
  assert_release_published "${root}"
}

test_release_unrelated_changes() {
  local root="${TEST_DIR}" before actual
  prepare_release_fixture "${root}"
  printf 'Unrelated file\n' > other.txt
  assert_release_refused 'changes outside CHANGELOG.md' 'other.txt'
  release_env git add other.txt
  assert_release_refused 'changes outside CHANGELOG.md' 'other.txt'
  release_env git rm --cached -- other.txt
  rm -- other.txt
  printf '\n# Unrelated change.\n' >> borg-backup
  assert_release_refused 'changes outside CHANGELOG.md' 'borg-backup'
  release_env git add borg-backup
  assert_release_refused 'changes outside CHANGELOG.md' 'borg-backup'
  release_env git restore --staged --worktree borg-backup
  mkdir .git/borg-backup-wrapper-release.lock
  before=$(set -e; release_repository_state)
  release_capture v1.2.3
  assert_status 1
  assert_contains "${TEST_DIR}/stderr" 'Cannot acquire the release lock at .git/borg-backup-wrapper-release.lock'
  actual=$(set -e; release_repository_state)
  assert_equal "${actual}" "${before}"
  rmdir .git/borg-backup-wrapper-release.lock
}

test_retry_after_formatting_release_files() {
  local root="${TEST_DIR}" actual
  prepare_release_fixture "${root}"
  printf '\n## Formatting test\n\n-    Example.\n' >> README.md
  release_env git add README.md
  release_env git commit --quiet -m 'Unformatted README'
  printf '\n## Formatting test\n\n- Example.\n' >> "${root}/expected-readme"
  sed -i 's/^- <!-- Issue context/-    <!-- Issue context/' CHANGELOG.md
  release_env git add CHANGELOG.md
  printf '#!/bin/sh\nexit 1\n' > .git/hooks/pre-commit
  chmod +x .git/hooks/pre-commit
  release_capture v1.2.3
  assert_status 1
  assert_contains "${TEST_DIR}/stderr" 'Commit failed'
  actual=$(set -e; release_env git status --short -- CHANGELOG.md)
  assert_equal "${actual}" 'MM CHANGELOG.md'
  cmp -s -- README.md "${root}/expected-readme" || fail 'README was not formatted'
  rm -- .git/hooks/pre-commit
  assert_release_published "${root}"
}

test_retry_after_failed_tag() {
  local root="${TEST_DIR}" commit actual
  prepare_release_fixture "${root}"
  release_env git config tag.gpgSign true
  release_env git config gpg.program false
  release_capture v1.2.3
  [[ ${STATUS} != 0 ]] || fail 'Tag creation unexpectedly succeeded'
  commit=$(set -e; release_env git rev-parse HEAD)
  actual=$(set -e; release_env git log -1 --format=%s)
  assert_equal "${actual}" 'chore: release v1.2.3'
  release_env git config --unset tag.gpgSign
  release_env git config --unset gpg.program
  release_env git tag v1.2.3
  assert_release_refused 'lightweight tag'
  release_env git tag -d v1.2.3
  release_env git tag -a -m conflict v1.2.3 HEAD^
  assert_release_refused 'already points to a different commit'
  release_env git tag -d v1.2.3
  assert_release_published "${root}"
  actual=$(set -e; release_env git rev-parse HEAD)
  assert_equal "${actual}" "${commit}"
}

test_existing_tag_validation() {
  local root scenario subject
  for scenario in wrong-subject outdated-readme unrelated-files; do
    root="${TEST_DIR}/${scenario}"
    prepare_release_fixture "${root}"
    subject='chore: release v1.2.3'
    case "${scenario}" in
      wrong-subject)
        cp -- "${root}/expected-readme" README.md
        subject='Prepare release notes'
        ;;
      unrelated-files)
        cp -- "${root}/expected-readme" README.md
        printf 'Unrelated release content.\n' > other
        release_env git add other
        ;;
      outdated-readme) ;;
      *) fail "Unknown scenario ${scenario}" ;;
    esac
    release_env git add CHANGELOG.md README.md
    release_env git commit --quiet -m "${subject}"
    release_env git tag -a -m release v1.2.3
    case "${scenario}" in
      wrong-subject) assert_release_refused 'chore: release v1.2.3' ;;
      unrelated-files) assert_release_refused 'Release commit contains changes outside README.md and CHANGELOG.md' ;;
      outdated-readme) assert_release_refused 'README.md' 'outdated release examples' ;;
      *) fail "Unknown scenario ${scenario}" ;;
    esac
  done
}

test_retry_after_rejected_push() {
  local root="${TEST_DIR}" before actual commit tag_object
  prepare_release_fixture "${root}"
  # Reject only the tag. Atomic push must also leave main unchanged.
  # shellcheck disable=SC2016
  printf '#!/bin/sh\n[ "${1}" != refs/tags/v1.2.3 ]\n' > "${root}/origin.git/hooks/update"
  chmod +x "${root}/origin.git/hooks/update"
  before=$(set -e; release_env git ls-remote origin)
  release_capture v1.2.3
  assert_status 1
  assert_contains "${TEST_DIR}/stderr" 'Push failed'
  actual=$(set -e; release_env git ls-remote origin)
  assert_equal "${actual}" "${before}"
  commit=$(set -e; release_env git rev-parse HEAD)
  tag_object=$(set -e; release_env git rev-parse v1.2.3)
  printf '\n- More notes.\n' >> CHANGELOG.md
  assert_release_refused 'Release files have changed' 'CHANGELOG.md'
  release_env git restore --worktree CHANGELOG.md
  rm -- "${root}/origin.git/hooks/update"
  assert_release_published "${root}"
  actual=$(set -e; release_env git rev-parse HEAD)
  assert_equal "${actual}" "${commit}"
  actual=$(set -e; release_env git rev-parse v1.2.3)
  assert_equal "${actual}" "${tag_object}"
  before=$(set -e; release_repository_state)
  assert_release_published "${root}"
  actual=$(set -e; release_repository_state)
  assert_equal "${actual}" "${before}"
}

# Execute the actual installation block against local release artifacts.
# The mock commands reject unexpected URLs and install only inside the test root.
verify_installation_artifacts() {
  local root="$1" version="$2" scenario directory
  mkdir -p -- "${root}/bin" "${root}/artifacts"
  cp -- borg-backup "${root}/artifacts/borg-backup"
  (
    cd -- "${root}/artifacts"
    sha256sum -- borg-backup > borg-backup.sha256sum
    sha256sum -c borg-backup.sha256sum
  )
  awk '
    /^### Manual$/ { manual = 1 }
    manual && /^```bash$/ { code = 1; next }
    code && /^```$/ { exit }
    code { print }
  ' README.md > "${root}/install.bash"
  [[ -s ${root}/install.bash ]] || fail 'Manual installation block is missing'

  cat > "${root}/bin/curl" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ $# == 3 && $1 == -fsSLo && $3 == "${RELEASE_URL}/$2" ]]
case "$2" in
  borg-backup|borg-backup.sha256sum) cp -- "${ARTIFACT_DIR}/$2" "$2" ;;
  *) exit 2 ;;
esac
MOCK
  cat > "${root}/bin/sudo" <<'MOCK'
#!/bin/bash
set -euo pipefail
touch -- "${INSTALL_DIR}/called"
[[ $# == 5 && $1 == install && $2 == -m && $3 == 0755 &&
   $4 == borg-backup && $5 == /usr/local/bin/borg-backup ]]
install -m 0755 -- "$4" "${INSTALL_DIR}/borg-backup"
MOCK
  chmod +x -- "${root}/bin/curl" "${root}/bin/sudo"

  for scenario in valid tampered missing-checksum wrong-name; do
    directory="${root}/${scenario}"
    mkdir -p -- "${directory}"/{artifacts,download,install}
    cp -- "${root}/artifacts/"{borg-backup,borg-backup.sha256sum} "${directory}/artifacts/"
    case "${scenario}" in
      valid) ;;
      tampered) printf '\n# Changed artifact\n' >> "${directory}/artifacts/borg-backup" ;;
      missing-checksum) rm -- "${directory}/artifacts/borg-backup.sha256sum" ;;
      wrong-name) sed -i 's/  borg-backup$/  another-file/' "${directory}/artifacts/borg-backup.sha256sum" ;;
      *) fail "Unknown installation scenario: ${scenario}" ;;
    esac
    (
      cd -- "${directory}/download"
      run_capture env -i "HOME=${TEST_DIR}/home" "PATH=${root}/bin:/usr/bin:/bin" LC_ALL=C \
        "ARTIFACT_DIR=${directory}/artifacts" "INSTALL_DIR=${directory}/install" \
        "RELEASE_URL=https://github.com/octivi/borg-backup-wrapper/releases/download/v${version}" \
        /bin/bash "${root}/install.bash"
      if [[ ${scenario} == valid ]]; then
        assert_status 0
        [[ -f ${directory}/install/called && -x ${directory}/install/borg-backup ]]
        cmp -- "${directory}/install/borg-backup" "${root}/artifacts/borg-backup"
        run_capture env -i "HOME=${TEST_DIR}/home" PATH=/usr/bin:/bin LC_ALL=C \
          "${directory}/install/borg-backup" -h
        assert_status 0
        assert_contains "${TEST_DIR}/stderr" 'Usage:'
      else
        assert_status 1
        [[ ! -e ${directory}/install/called && ! -e ${directory}/install/borg-backup ]] ||
          fail "Installation ran for ${scenario} artifacts"
      fi
    )
  done
}

test_release_installation_artifacts() {
  local root="${TEST_DIR}"
  prepare_release_fixture "${root}"
  assert_release_published "${root}"
  verify_installation_artifacts "${root}/installation" 1.2.3
}

run_test test_stable_release_tags
run_test test_invalid_release_changelogs
run_test test_valid_release_changelog
run_test test_partially_staged_changelog
run_test test_release_pending_readme
run_test test_release_unrelated_changes
run_test test_retry_after_formatting_release_files
run_test test_retry_after_failed_tag
run_test test_existing_tag_validation
run_test test_retry_after_rejected_push
run_test test_release_installation_artifacts
