# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_config() {
  setup_mock
  local -a cmd=("${TEST_ENV[@]}" "${WRAPPER}")
  run_capture "${TEST_ENV[@]}" BORG_REPO=repo BORG_PASSPHRASE=x "${WRAPPER}" -c missing list
  assert_status 2
  run_capture "${cmd[@]}" -c '' list
  assert_status 2
  run_capture "${cmd[@]}" -c "${TEST_DIR}" list
  assert_status 2
  printf 'false\n' > "${TEST_DIR}/bad"
  run_capture "${cmd[@]}" -c "${TEST_DIR}/bad" list
  assert_status 1
  printf 'touch %q\n' "${TEST_DIR}/ran" > "${TEST_DIR}/bin/config"
  cd "${TEST_DIR}/home" || exit
  run_capture "${cmd[@]}" -c config list
  assert_status 2
  [[ ! -e ${TEST_DIR}/ran ]]
  cat >> "${CONFIG}" <<CONFIG
printf 'run\\n' >> '${TEST_DIR}/count'
COMMAND=prune
set -- other
BORG_PATHS=('source with space')
CONFIG
  run_capture "${cmd[@]}" -c "${CONFIG}" unknown
  assert_status 2
  [[ ! -e ${TEST_DIR}/count ]]
  run_capture "${cmd[@]}" -c "${CONFIG}" list --short
  assert_status 0
  mock_args 1
  assert_equal "${ARGS[0]}" list
  assert_equal "${ARGS[-3]}" --short
  run_capture "${cmd[@]}" -c "${CONFIG}" create+prune+check
  assert_status 0
  assert_equal "$(<"${TEST_DIR}/count")" $'run\nrun'
  mock_args 2
  assert_equal "${ARGS[-1]}" 'source with space'
  mock_args 4
  assert_equal "${ARGS[0]}" check
}
run_test test_config

test_default_config() {
  setup_mock
  local copy="${TEST_DIR}/wrapper"
  sed "s|/etc/borg-backup.conf|${TEST_DIR}/absent.conf|g" "${WRAPPER}" > "${copy}"
  chmod +x "${copy}"
  run_capture "${TEST_ENV[@]}" BORG_REPO=repo BORG_PASSPHRASE=x "${copy}" list
  assert_status 0
  run_capture "${TEST_ENV[@]}" BORG_REPO=repo BORG_PASSPHRASE=x BORG_CONFIG_FILE=missing "${copy}" list
  assert_status 2
}
run_test test_default_config

test_config_trailing_newlines() {
  setup_mock
  local exact="${CONFIG}"$'\n\n'
  cp -- "${CONFIG}" "${exact}"
  printf 'touch %q\n' "${TEST_DIR}/wrong" >> "${CONFIG}"
  printf 'touch %q\n' "${TEST_DIR}/right" >> "${exact}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${exact}" list
  assert_status 0
  [[ -e ${TEST_DIR}/right && ! -e ${TEST_DIR}/wrong ]]
  rm -- "${TEST_DIR}/right"
  run_capture "${TEST_ENV[@]}" BORG_CONFIG_FILE="${exact}" "${WRAPPER}" list
  assert_status 0
  [[ -e ${TEST_DIR}/right && ! -e ${TEST_DIR}/wrong ]]
}
run_test test_config_trailing_newlines
