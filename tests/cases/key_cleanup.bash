# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_key_cleanup() {
  setup_mock
  local foreign="${TEST_DIR}/foreign"
  mkdir -- "${foreign}"
  cat > "${TEST_DIR}/bin/rm" <<'MOCK'
#!/bin/bash
printf '%s\0' "$@" >> "${MOCK_CALLS}/removed"
MOCK
  chmod +x "${TEST_DIR}/bin/rm"
  run_capture "${TEST_ENV[@]}" "_BORG_KEY_TMPDIR=${foreign}" "${WRAPPER}" -h
  assert_status 0
  [[ ! -e ${TEST_DIR}/calls/removed ]] || fail 'Help requested deletion'
  run_capture "${TEST_ENV[@]}" "_BORG_KEY_TMPDIR=${foreign}" "${WRAPPER}" -Z
  [[ ${STATUS} != 0 ]]
  [[ ! -e ${TEST_DIR}/calls/removed ]] || fail 'Bad option requested deletion'
  run_capture "${TEST_ENV[@]}" "_BORG_KEY_TMPDIR=${foreign}" "${WRAPPER}" -c "${CONFIG}" list
  assert_status 0
  [[ ! -e ${TEST_DIR}/calls/removed ]] || fail 'List requested deletion'

  cat > "${TEST_DIR}/bin/mktemp" <<'MOCK'
#!/bin/bash
if [[ $1 == -d && ${2:-} == -- ]]; then
  exit 73
fi
exec /usr/bin/mktemp "$@"
MOCK
  chmod +x "${TEST_DIR}/bin/mktemp"
  run_capture "${TEST_ENV[@]}" "_BORG_KEY_TMPDIR=${foreign}" "${WRAPPER}" -c "${CONFIG}" get-key "${TEST_DIR}/export"
  assert_status 73
  [[ ! -e ${TEST_DIR}/calls/removed ]] || fail 'Failed mktemp requested deletion'
  rm -- "${TEST_DIR}/bin/mktemp"

  local expected_status fail_command
  for expected_status in 0 42; do
    fail_command=key
    if [[ ${expected_status} == 0 ]]; then
      fail_command=''
    fi
    run_capture "${TEST_ENV[@]}" "_BORG_KEY_TMPDIR=${foreign}" "MOCK_FAIL_COMMAND=${fail_command}" MOCK_KEY_CONTENT=mock-key-material "MOCK_STATUS=${expected_status}" \
      "${WRAPPER}" -c "${CONFIG}" get-key "${TEST_DIR}/export-${expected_status}"
    assert_status "${expected_status}"
    local -a removed
    mapfile -d '' -t removed < "${TEST_DIR}/calls/removed"
    assert_equal "${#removed[@]}" 3
    assert_equal "${removed[0]}" -rf
    assert_equal "${removed[1]}" --
    [[ ${removed[2]} == "${TEST_DIR}/.borg-key."* && -d ${removed[2]} ]] || fail 'Unexpected removal target'
    rm -rf -- "${removed[2]}"
    rm -- "${TEST_DIR}/calls/removed"
  done
}

run_test test_key_cleanup
