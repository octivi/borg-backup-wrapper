# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_shared_retention() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'test data\n' > source
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  local host
  host="$(hostname)"
  create_retention_archive "${host}-A-1" 08
  create_retention_archive "${host}-B-1" 08
  create_retention_archive "${host}-A-2" 09
  create_retention_archive "${host}-B-2" 09
  local -a list=("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase borg list
    --format '{archive} {id}{NL}' "${TEST_DIR}/repo")
  "${list[@]}" > before
  printf '\nBORG_ARCHIVE_NAME="{hostname}-A-{now:%%Y-%%m-%%dT%%H:%%M:%%S}"\nBORG_OPTIONS_PRUNE=("--glob-archives={hostname}-A-*" --keep-daily=1)\n' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune --dry-run
  assert_status 0
  grep -F 'Would prune:' "${TEST_DIR}/stderr" > would-prune
  assert_contains would-prune "${host}-A-1"
  assert_not_contains would-prune "${host}-B-"
  "${list[@]}" > simulated
  cmp -- before simulated

  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune
  assert_status 0
  "${list[@]}" > after
  assert_not_contains after "${host}-A-1 "
  assert_contains after "${host}-A-2 "
  awk -v prefix="${host}-B-" 'index($1, prefix) == 1' before > before-b
  awk -v prefix="${host}-B-" 'index($1, prefix) == 1' after > after-b
  cmp -- before-b after-b
  local count
  count="$(wc -l < after)"
  assert_equal "${count}" 3
}

run_test test_shared_retention
