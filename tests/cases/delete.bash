# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_delete_scope() {
  setup_mock
  local arg
  for arg in '' :: --force --glob-archives='*' other::A '{now}' --dry-run; do
    run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete "${arg}"
    assert_status 2
  done
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete
  assert_status 2
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete A B
  assert_status 2
  run_capture "${TEST_ENV[@]}" BORG_DELETE_I_KNOW_WHAT_I_AM_DOING=YES "${WRAPPER}" -c "${CONFIG}" delete A
  assert_status 2
  local invalid
  for invalid in $'A\n' $'\n' $'::\n' $'A\n\n' $'A\r' $'A\nB'; do
    run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete --dry-run "${invalid}"
    assert_status 2
    [[ ! -e ${TEST_DIR}/calls/order ]]
  done
  [[ ! -e ${TEST_DIR}/calls/order ]]
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" delete --dry-run 'A B'
  assert_status 0
  mock_args 1
  assert_equal "${ARGS[-1]}" '::A B'
}
run_test test_delete_scope
