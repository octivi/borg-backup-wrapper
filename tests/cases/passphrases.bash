# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_passphrase_options() {
  setup_mock
  printf '%s\n' 'unset BORG_PASSPHRASE' 'BORG_PASSCOMMAND="cat /private/passphrase"' 'BORG_PASSPHRASE_FD=3' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list
  assert_status 0
  local call_dir
  call_dir="$(sed -n '1p' "${TEST_DIR}/calls/order")"
  [[ ! -e ${call_dir}/BORG_PASSPHRASE ]]
  assert_equal "$(<"${call_dir}/BORG_PASSCOMMAND")" 'cat /private/passphrase'
  assert_equal "$(<"${call_dir}/BORG_PASSPHRASE_FD")" 3

  printf '%s\n' 'BORG_PASSPHRASE=""' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune+check
  assert_status 0
  local index
  for index in 2 3; do
    call_dir="$(sed -n "${index}p" "${TEST_DIR}/calls/order")"
    [[ -f ${call_dir}/BORG_PASSPHRASE && ! -s ${call_dir}/BORG_PASSPHRASE ]]
  done
}

test_passphrase_fd_scope() {
  setup_mock
  printf '%s\n' 'unset BORG_PASSPHRASE BORG_PASSCOMMAND' 'BORG_PASSPHRASE_FD=3' 'BORG_PATHS=(source)' >> "${CONFIG}"
  local cycle
  for cycle in create+prune create+prune+check prune+check; do
    run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" "${cycle}"
    assert_status 2
  done
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" get-key "${TEST_DIR}/key"
  assert_status 2
  [[ ! -e ${TEST_DIR}/calls/order && ! -e ${TEST_DIR}/key ]]

  printf '%s\n' 'BORG_PASSCOMMAND="cat /private/passphrase"' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune+check
  assert_status 0
  mock_args 1
  assert_equal "${ARGS[0]}" prune
  mock_args 2
  assert_equal "${ARGS[0]}" check
}
run_test test_passphrase_options
run_test test_passphrase_fd_scope
