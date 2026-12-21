# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-FileContributor: Marcin Engelmann <mengelmann@octivi.com>
# SPDX-License-Identifier: MIT

test_usage_and_version() {
  setup_env
  local -a cmd=("${TEST_ENV[@]}" "${WRAPPER}")
  local flag
  for flag in -h --help; do
    run_capture "${cmd[@]}" "${flag}"
    assert_status 0
    assert_contains "${TEST_DIR}/stderr" 'Usage:'
    assert_contains "${TEST_DIR}/stderr" 'Borg 1.x'
    [[ ! -s ${TEST_DIR}/stdout && ! -e ${TEST_DIR}/base/logs ]]
  done
  for flag in -z -c; do
    run_capture "${cmd[@]}" "${flag}"
    assert_status 2
    assert_contains "${TEST_DIR}/stderr" 'help'
    assert_not_contains "${TEST_DIR}/stderr" 'Usage:'
  done
  # Isolate PATH from any system installation of Borg while supplying OBB tools.
  local path_tool
  for path_tool in dirname sed; do
    local executable
    executable="$(type -P "${path_tool}")"
    ln -s -- "${executable}" "${TEST_DIR}/bin/${path_tool}"
  done
  run_capture "${TEST_ENV[@]}" "PATH=${TEST_DIR}/bin" "${WRAPPER}" -c "${CONFIG}" list
  assert_status 2
  assert_contains "${TEST_DIR}/stderr" 'Cannot find'
  setup_mock
  printf 'BORG_PASSPHRASE=x\n' > "${TEST_DIR}/missing-repo"
  run_capture "${cmd[@]}" -c "${TEST_DIR}/missing-repo" list
  assert_status 2
  assert_contains "${TEST_DIR}/stderr" BORG_REPO
  run_capture "${TEST_ENV[@]}" MOCK_VERSION='unreadable-version' "${WRAPPER}" -c "${CONFIG}" list
  assert_status 2
  run_capture "${TEST_ENV[@]}" MOCK_VERSION='borg 2.0.0' "${WRAPPER}" -c "${CONFIG}" list
  assert_status 2
  run_capture "${TEST_ENV[@]}" MOCK_VERSION_STATUS=38 "${WRAPPER}" -c "${CONFIG}" list
  assert_status 38
  [[ ! -e ${TEST_DIR}/calls/order && ! -e ${TEST_DIR}/base/logs ]]
  rm -f -- "${TEST_DIR}/calls/versions"
  run_capture "${cmd[@]}" -c "${CONFIG}" create+prune+check source
  assert_status 0
  assert_equal "$(<"${TEST_DIR}/calls/versions")" version
  assert_contains "${TEST_DIR}/stderr" 'Borg version: borg 1.4.5'
  # These mocks exercise version acceptance independently of real Borg compatibility.
  local version
  for version in 'borg 1.0.0' 'borg 1.4.5rc1' 'borg 1.4.5+distribution'; do
    run_capture "${TEST_ENV[@]}" MOCK_VERSION="${version}" "${WRAPPER}" -c "${CONFIG}" list
    assert_status 0
    assert_contains "${TEST_DIR}/stderr" "Borg version: ${version}"
  done
}
run_test test_usage_and_version
