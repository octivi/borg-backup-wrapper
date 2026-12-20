# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

assert_key_private() {
  local file
  for file in "${TEST_DIR}/stdout" "${TEST_DIR}/stderr"; do
    assert_not_contains "${file}" test-passphrase
    assert_not_contains "${file}" 'mock-key-material'
  done
  if [[ -d ${TEST_DIR}/base/logs ]]; then
    find "${TEST_DIR}/base/logs" -type f -print0 > "${TEST_DIR}/logfiles"
    while IFS= read -r -d '' file; do
      assert_not_contains "${file}" test-passphrase
      assert_not_contains "${file}" 'mock-key-material'
    done < "${TEST_DIR}/logfiles"
  fi
}

test_key_export() {
  setup_mock
  local dest="${TEST_DIR}/key with space"
  local -a command=("${TEST_ENV[@]}" MOCK_KEY_CONTENT=mock-key-material \
    MOCK_STDOUT=mock-key-material MOCK_STDERR=test-passphrase "${WRAPPER}" -c "${CONFIG}" get-key)

  run_capture "${command[@]}"
  [[ ${STATUS} != 0 ]] || fail 'Missing destination accepted'
  assert_key_private
  run_capture "${command[@]}" ''
  [[ ${STATUS} != 0 ]] || fail 'Empty destination accepted'
  assert_key_private
  run_capture "${command[@]}" "${dest}" extra
  [[ ${STATUS} != 0 ]] || fail 'Extra destination accepted'
  assert_key_private
  [[ ! -e ${TEST_DIR}/calls/order ]] || fail 'Invalid arguments invoked Borg'

  local stage
  for stage in info key; do
    run_capture "${TEST_ENV[@]}" "MOCK_FAIL_COMMAND=${stage}" MOCK_STATUS=73 MOCK_KEY_CONTENT=mock-key-material \
      MOCK_STDOUT=mock-key-material MOCK_STDERR=test-passphrase "${WRAPPER}" -c "${CONFIG}" get-key "${dest}"
    assert_status 73
    [[ ! -e ${dest} ]]
    assert_key_private
  done

  run_capture "${TEST_ENV[@]}" MOCK_KEY_CONTENT='' "${WRAPPER}" -c "${CONFIG}" get-key "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Empty key export accepted'
  [[ ! -e ${dest} ]]
  assert_key_private

  run_capture "${command[@]}" "${TEST_DIR}/missing/child"
  [[ ${STATUS} != 0 ]] || fail 'Missing destination directory accepted'
  assert_key_private

  cat > "${TEST_DIR}/bin/chmod" <<'MOCK'
#!/bin/bash
exit 74
MOCK
  chmod +x "${TEST_DIR}/bin/chmod"
  run_capture "${command[@]}" "${dest}"
  assert_status 74
  [[ ! -e ${dest} ]]
  assert_key_private
  rm -- "${TEST_DIR}/bin/chmod"

  printf 'old' > "${dest}"
  run_capture "${command[@]}" "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Existing key overwritten'
  assert_equal "$(<"${dest}")" old
  assert_key_private
  rm -- "${dest}"
  mkdir -- "${dest}"
  run_capture "${command[@]}" "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Directory accepted as destination'
  [[ -d ${dest} ]]
  assert_key_private
  rmdir -- "${dest}"
  local target="${TEST_DIR}/symlink-target"
  ln -s -- "${target}" "${dest}"
  run_capture "${command[@]}" "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Dangling symlink accepted'
  [[ -L ${dest} && ! -e ${target} ]]
  assert_key_private
  printf 'original' > "${target}"
  run_capture "${command[@]}" "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Symlink accepted'
  [[ -L ${dest} ]]
  assert_equal "$(<"${target}")" original
  assert_key_private
  rm -- "${dest}"

  cat > "${TEST_DIR}/bin/ln" <<'MOCK'
#!/bin/bash
printf 'racing writer' > "${@: -1}"
exec /usr/bin/ln "$@"
MOCK
  chmod +x "${TEST_DIR}/bin/ln"
  run_capture "${command[@]}" "${dest}"
  [[ ${STATUS} != 0 ]] || fail 'Publication collision accepted'
  assert_equal "$(<"${dest}")" 'racing writer'
  assert_key_private
  rm -- "${dest}" "${TEST_DIR}/bin/ln"

  run_capture "${command[@]}" "${dest}"
  assert_status 0
  assert_equal "$(<"${dest}")" mock-key-material
  local mode
  mode="$(stat -c '%a' -- "${dest}")"
  assert_equal "${mode}" 600
  assert_key_private
  if compgen -G "${TEST_DIR}/.borg-key.*" >/dev/null; then
    fail 'Temporary key directory was left behind'
  fi
}

run_test test_key_export
