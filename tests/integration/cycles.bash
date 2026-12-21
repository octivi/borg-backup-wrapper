# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_cycle_simulation() {
  setup_real
  local repo other source before_repo before_other after_repo after_other
  repo="${TEST_DIR}/repo"
  other="${TEST_DIR}/other"
  source="${TEST_DIR}/source with spaces"
  printf 'cycle data\n' > "${source}"
  local -a borg_cmd=("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase borg)
  local repository
  for repository in "${repo}" "${other}"; do
    "${borg_cmd[@]}" init --encryption=repokey-blake2 "${repository}" > /dev/null 2>&1
    "${borg_cmd[@]}" create --timestamp 2026-01-01T10:00:00 "${repository}::A" "${source}" > /dev/null 2>&1
    "${borg_cmd[@]}" create --timestamp 2026-01-01T10:01:00 "${repository}::B" "${source}" > /dev/null 2>&1
  done
  before_repo="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}' "${repo}")"
  before_other="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}' "${other}")"
  cat >> "${CONFIG}" <<'CONFIG'
BORG_ARCHIVE_NAME=new
BORG_KEEP_HOURLY=0
BORG_KEEP_DAILY=1
BORG_KEEP_WEEKLY=0
BORG_KEEP_MONTHLY=0
BORG_KEEP_YEARLY=0
CONFIG
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune+check --dry-run "${source}"
  assert_status 0
  assert_contains "${TEST_DIR}/stderr" 'Would prune'
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune+check -n
  assert_status 0
  run_capture "${TEST_ENV[@]}" BORG_KEEP_WITHIN=0d "${WRAPPER}" -c "${CONFIG}" create+prune "${source}"
  assert_status 2
  after_repo="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}' "${repo}")"
  assert_equal "${after_repo}" "${before_repo}"
  printf '%s\n' 'BORG_OPTIONS_PRUNE=(--prefix=A- --glob-archives=A-*)' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune "${source}"
  assert_status 2
  after_repo="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}' "${repo}")"
  assert_equal "${after_repo}" "${before_repo}"
  printf 'BORG_OPTIONS_PRUNE=(%q)\n' "${other}" >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune "${source}"
  assert_status 2
  after_repo="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}' "${repo}")"
  after_other="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}' "${other}")"
  assert_equal "${after_repo}" "${before_repo}"
  assert_equal "${after_other}" "${before_other}"
}
run_test test_cycle_simulation

test_cycle_collision() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'backup data\n' > source
  local -a cmd=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}")
  local -a borg_cmd=("${TEST_ENV[@]}" "BORG_REPO=${TEST_DIR}/repo" BORG_PASSPHRASE=test-passphrase borg)
  "${borg_cmd[@]}" init --encryption=repokey-blake2 > /dev/null 2>&1
  "${borg_cmd[@]}" create --timestamp 2026-01-01T10:00:00 ::A source > /dev/null 2>&1
  "${borg_cmd[@]}" create --timestamp 2026-01-01T10:01:00 ::B source > /dev/null 2>&1
  printf 'set +e\nBORG_ARCHIVE_NAME=B\nBORG_OPTIONS_PRUNE=(--keep-last=1)\n' >> "${CONFIG}"
  local before after
  before="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}')"
  run_capture "${cmd[@]}" create+prune+check source
  assert_status 2
  assert_not_contains "${TEST_DIR}/stderr" 'Command: prune'
  assert_not_contains "${TEST_DIR}/stderr" 'Command: check'
  after="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}')"
  assert_equal "${after}" "${before}"
  printf 'BORG_ARCHIVE_NAME=C\n' >> "${CONFIG}"
  run_capture "${cmd[@]}" create+prune+check source
  assert_status 0
  after="$("${borg_cmd[@]}" list --short)"
  assert_equal "${after}" C
}
run_test test_cycle_collision

test_cycle_empty_stdin_paths() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'original\0data\377' > 'source file'
  local -a cmd=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}")
  local -a borg_cmd=("${TEST_ENV[@]}" "BORG_REPO=${TEST_DIR}/repo" BORG_PASSPHRASE=test-passphrase borg)
  "${borg_cmd[@]}" init --encryption=repokey-blake2 > /dev/null 2>&1
  "${borg_cmd[@]}" create --timestamp 2026-01-01T10:00:00 ::A 'source file' > /dev/null 2>&1
  "${borg_cmd[@]}" create --timestamp 2026-01-01T10:01:00 ::B 'source file' > /dev/null 2>&1
  printf 'BORG_ARCHIVE_NAME=C\nBORG_OPTIONS_CREATE=(--paths-from-stdin)\nBORG_OPTIONS_PRUNE=(--keep-last=1)\n' >> "${CONFIG}"
  local before after cycle archive
  before="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}')"
  for cycle in create+prune create+prune+check; do
    run_capture "${cmd[@]}" "${cycle}" < /dev/null
    assert_status 2
    assert_contains "${TEST_DIR}/stderr" 'Empty source path list'
    after="$("${borg_cmd[@]}" list --format '{archive} {id}{NL}')"
    assert_equal "${after}" "${before}"
  done
  for archive in A B; do
    run_capture "${cmd[@]}" extract --stdout "${archive}" 'source file'
    assert_status 0
    cmp 'source file' "${TEST_DIR}/stdout"
  done

  printf 'source file' > "${TEST_DIR}/paths"
  run_capture "${cmd[@]}" create+prune < "${TEST_DIR}/paths"
  assert_status 0
  run_capture "${cmd[@]}" extract --stdout C 'source file'
  assert_status 0
  cmp 'source file' "${TEST_DIR}/stdout"

  printf 'BORG_ARCHIVE_NAME=D\n%s\n' 'BORG_OPTIONS_CREATE=(--paths-from-stdin --paths-delimiter "\0")' >> "${CONFIG}"
  printf 'source file\0' > "${TEST_DIR}/paths"
  run_capture "${cmd[@]}" create+prune+check < "${TEST_DIR}/paths"
  assert_status 0
  run_capture "${cmd[@]}" extract --stdout D 'source file'
  assert_status 0
  cmp 'source file' "${TEST_DIR}/stdout"
}
run_test test_cycle_empty_stdin_paths
