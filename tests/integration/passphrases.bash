# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_passphrase_sources() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'source bytes\n' > source
  ( umask 077; printf 'test-passphrase\n' > 'passphrase file' )
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  assert_status 0

  printf '%s\n' 'unset BORG_PASSPHRASE' 'BORG_PASSPHRASE_FD=99' 'BORG_PATHS=(source)' >> "${CONFIG}"
  printf 'BORG_PASSCOMMAND=%q\n' "cat '${TEST_DIR}/passphrase file'" >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune+check
  assert_status 0

  printf '%s\n' 'BORG_PASSCOMMAND=/bin/false' 'BORG_PASSPHRASE=test-passphrase' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  assert_status 0

  printf '%s\n' 'unset BORG_PASSPHRASE' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  [[ ${STATUS} != 0 ]] || fail 'Failed passcommand accepted'
  assert_not_contains "${TEST_DIR}/stdout" test-passphrase
  assert_not_contains "${TEST_DIR}/stderr" test-passphrase

  printf '%s\n' 'unset BORG_PASSCOMMAND' 'BORG_PASSPHRASE_FD=3' >> "${CONFIG}"
  run_capture bash -c 'printf "%s\n" test-passphrase | "$@" 3<&0 </dev/null' bash \
    "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  assert_status 0
  assert_not_contains "${TEST_DIR}/stdout" test-passphrase
  assert_not_contains "${TEST_DIR}/stderr" test-passphrase
  local log
  for log in "${TEST_DIR}"/base/logs/*.log; do
    [[ -f ${log} ]] || continue
    assert_not_contains "${log}" test-passphrase
  done
}

test_empty_and_unencrypted_passphrase() {
  setup_real
  printf '%s\n' 'BORG_PASSPHRASE=""' 'BORG_PASSCOMMAND=/bin/false' 'BORG_PASSPHRASE_FD=99' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  assert_status 0
  assert_contains "${TEST_DIR}/stdout" 'repokey'

  printf 'BORG_REPO=%q\n' "${TEST_DIR}/unencrypted" >> "${CONFIG}"
  printf '%s\n' 'unset BORG_PASSPHRASE BORG_PASSCOMMAND BORG_PASSPHRASE_FD' 'BORG_ENCRYPTION=none' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  assert_status 0
  assert_contains "${TEST_DIR}/stdout" 'Encrypted: No'

  printf 'BORG_REPO=%q\n' "${TEST_DIR}/new-passphrase" >> "${CONFIG}"
  printf '%s\n' 'BORG_ENCRYPTION=repokey-blake2' 'BORG_NEW_PASSPHRASE=new-pass-test' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  assert_not_contains "${TEST_DIR}/stdout" new-pass-test
  assert_not_contains "${TEST_DIR}/stderr" new-pass-test
  printf '%s\n' 'unset BORG_NEW_PASSPHRASE' 'BORG_PASSPHRASE=new-pass-test' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" info
  assert_status 0
  assert_contains "${TEST_DIR}/stdout" 'repokey'
}
run_test test_passphrase_sources
run_test test_empty_and_unencrypted_passphrase
