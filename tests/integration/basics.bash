# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_restore() {
  setup_real
  cd "${TEST_DIR}" || exit
  mkdir source restore
  printf 'test data\0\377\n' > 'source/file with space'
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create source
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list --short
  assert_status 0
  local archive
  archive="$("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase borg list --short "${TEST_DIR}/repo")"
  [[ -n ${archive} ]]
  cd restore || exit
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" extract "::${archive}"
  assert_status 0
  cmp -- '../source/file with space' 'source/file with space'
}

run_test test_restore
