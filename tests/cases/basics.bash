# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_help() {
  setup_env
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -h
  assert_status 0
  assert_contains "${TEST_DIR}/stderr" 'Usage:'
  [[ ! -e ${TEST_DIR}/calls/order ]]
}

test_cycle_status() {
  setup_mock
  run_capture "${TEST_ENV[@]}" MOCK_FAIL_COMMAND=prune MOCK_STATUS=73 \
    "${WRAPPER}" -c "${CONFIG}" create+prune+check 'source with space'
  assert_status 73
  mock_args 1
  assert_equal "${ARGS[0]}" create
  mock_args 2
  assert_equal "${ARGS[0]}" prune
  local call_count
  call_count="$(wc -l < "${TEST_DIR}/calls/order")"
  assert_equal "${call_count}" 2
}

run_test test_help
run_test test_cycle_status
