# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_key_access() {
  setup_real
  local dest="${TEST_DIR}/key export"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" get-key "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Missing repository accepted'
  [[ ! -e ${dest} ]]
  assert_key_private

  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  local wrong_config="${TEST_DIR}/wrong.conf"
  cp -- "${CONFIG}" "${wrong_config}"
  printf '\nBORG_PASSPHRASE=wrong-passphrase\n' >> "${wrong_config}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${wrong_config}" get-key "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Incorrect passphrase accepted'
  [[ ! -e ${dest} ]]
  assert_key_private
  assert_not_contains "${TEST_DIR}/stdout" wrong-passphrase
  assert_not_contains "${TEST_DIR}/stderr" wrong-passphrase

  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" get-key "${dest}"
  assert_status 0
  [[ -s ${dest} ]]
  local mode
  mode="$(stat -c '%a' -- "${dest}")"
  assert_equal "${mode}" 600
  assert_key_private
  assert_not_contains "${TEST_DIR}/stdout" 'BORG_KEY'
  assert_not_contains "${TEST_DIR}/stderr" 'BORG_KEY'
  run_capture "${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase borg key export "${TEST_DIR}/repo" "${TEST_DIR}/expected"
  assert_status 0
  cmp -- "${dest}" "${TEST_DIR}/expected"
}

run_test test_key_access
