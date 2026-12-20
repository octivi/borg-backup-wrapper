# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_secrets() {
  setup_mock
  cat >> "${CONFIG}" <<'CONFIG'
BORG_REPO=secret-repository-marker
BORG_PASSPHRASE=secret-passphrase-marker
BORG_NEW_PASSPHRASE=secret-new-marker
BORG_PASSCOMMAND=secret-command-marker
BORG_OTHER=secret-other-marker
CONFIG
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" with-lock :: 'secret-argument-marker'
  assert_status 0
  run_capture "${TEST_ENV[@]}" MOCK_FAIL_COMMAND=with-lock MOCK_STATUS=73 \
    "${WRAPPER}" -c "${CONFIG}" with-lock :: 'secret-argument-marker'
  assert_status 73
  for file in "${TEST_DIR}/stdout" "${TEST_DIR}/stderr" "${TEST_DIR}/base/logs/"*; do
    assert_not_contains "${file}" secret-
    [[ ${file} != *secret-* ]]
  done
}
run_test test_secrets
