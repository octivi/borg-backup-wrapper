# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_restore() {
  setup_real
  cd "${TEST_DIR}" || exit
  mkdir source restore
  printf 'test data\0\377\n' > 'source/file with space'
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create source
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list --short
  assert_status 0
  local archive
  archive="$(<"${TEST_DIR}/stdout")"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list --json
  assert_status 0
  jq -e --arg archive "${archive}" '.archives[0].name == $archive' "${TEST_DIR}/stdout" >/dev/null
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" extract --stdout "::${archive}" 'source/file with space'
  assert_status 0
  cmp 'source/file with space' "${TEST_DIR}/stdout"
  [[ -n ${archive} ]]
  cd restore || exit
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" extract "::${archive}"
  assert_status 0
  cmp -- '../source/file with space' 'source/file with space'
}

run_test test_restore
