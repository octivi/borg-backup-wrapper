# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_delete_archive() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'data' > source
  local -a borg=("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase "BORG_REPO=${TEST_DIR}/repo" borg)
  "${borg[@]}" init --encryption=repokey-blake2
  "${borg[@]}" create ::A source
  "${borg[@]}" create ::B source
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete --dry-run --list A
  assert_status 0
  local archives
  archives="$("${borg[@]}" list --short)"
  assert_equal "${archives}" $'A\nB'
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete ::A
  assert_status 0
  archives="$("${borg[@]}" list --short)"
  assert_equal "${archives}" B
}
run_test test_delete_archive
