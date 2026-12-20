# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_scheduled_progress() {
  setup_real
  printf 'scheduled backup data\n' > "${TEST_DIR}/source"
  printf 'BORG_PATHS=(%q)\n' "${TEST_DIR}/source" >> "${CONFIG}"
  local -a command=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}")
  run_capture "${command[@]}" init
  assert_status 0
  run_capture "${command[@]}" create+prune+check
  assert_status 0
  assert_not_contains "${TEST_DIR}/stderr" $'\r'
  run_capture "${command[@]}" compact
  assert_status 0
  assert_not_contains "${TEST_DIR}/stderr" $'\r'
  run_capture "${command[@]}" compact --progress
  assert_status 0
  assert_contains "${TEST_DIR}/stderr" $'\r'
}
run_test test_scheduled_progress
