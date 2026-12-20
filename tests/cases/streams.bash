# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_streams() {
  setup_mock
  run_capture "${TEST_ENV[@]}" MOCK_STDOUT=child-out MOCK_STDERR=child-err MOCK_FAIL_COMMAND=with-lock MOCK_STATUS=73 \
    "${WRAPPER}" -c "${CONFIG}" with-lock :: true
  assert_status 73
  assert_equal "$(<"${TEST_DIR}/stdout")" child-out
  assert_contains "${TEST_DIR}/stderr" child-err
  assert_contains "${TEST_DIR}/stderr" 'Exit code: 73'
  for file in "${TEST_DIR}/base/logs/"*; do
    assert_not_contains "${file}" child-
  done
}
run_test test_streams
