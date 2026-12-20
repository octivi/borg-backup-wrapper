# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_create_stdin() {
  setup_real
  local -a borg=("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase "BORG_REPO=${TEST_DIR}/repo" borg)
  "${borg[@]}" init --encryption=repokey-blake2 >/dev/null 2>&1
  local suffix
  for suffix in no-lf lf; do
    printf 'stream-marker\0\377' > "${TEST_DIR}/data"
    if [[ ${suffix} == lf ]]; then printf '\n' >> "${TEST_DIR}/data"; fi
    local ending=''
    if [[ ${suffix} == lf ]]; then ending=$'\n'; fi
    printf 'stream-marker\0\377%s' "${ending}" | \
      "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create - > "${TEST_DIR}/stdout" 2> "${TEST_DIR}/stderr"
    local archive
    archive="$("${borg[@]}" list --short)"
    archive="${archive##*$'\n'}"
    "${borg[@]}" extract --stdout "::${archive}" > "${TEST_DIR}/restored"
    cmp "${TEST_DIR}/data" "${TEST_DIR}/restored"
    assert_not_contains "${TEST_DIR}/stdout" stream-marker
    assert_not_contains "${TEST_DIR}/stderr" stream-marker
    if grep -raFq stream-marker "${TEST_DIR}/base/logs"; then fail 'Data leaked to log'; fi
  done
}
run_test test_create_stdin
