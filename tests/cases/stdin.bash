# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_stdin() {
  setup_mock
  printf 'stdin-secret\0\377' > "${TEST_DIR}/data"
  printf 'stdin-secret\0\377' | "${TEST_ENV[@]}" MOCK_READ_STDIN=list \
    "${WRAPPER}" -c "${CONFIG}" list > "${TEST_DIR}/stdout" 2> "${TEST_DIR}/stderr"
  local call_dir
  call_dir="$(head -n 1 "${TEST_DIR}/calls/order")"
  cmp "${TEST_DIR}/data" "${call_dir}/stdin"
  assert_not_contains "${TEST_DIR}/stdout" stdin-secret
  assert_not_contains "${TEST_DIR}/stderr" stdin-secret
}
run_test test_stdin
