# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_real_arguments() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'a\0b' > 'source file'
  printf 'dash' > ./-file
  printf '\nBORG_ENCRYPTION=none\nBORG_ARCHIVE_NAME=paths\n' >> "${CONFIG}"
  local -a cmd=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}")
  run_capture "${cmd[@]}" init
  assert_status 0
  printf 'source file\n' | "${cmd[@]}" create --paths-from-stdin > "${TEST_DIR}/stdout" 2> "${TEST_DIR}/stderr"
  run_capture "${cmd[@]}" extract --stdout paths 'source file'
  assert_status 0
  cmp 'source file' "${TEST_DIR}/stdout"
  run_capture "${cmd[@]}" info paths
  assert_status 0
  run_capture "${cmd[@]}" with-lock :: printf '%s' '--child'
  assert_status 0
  assert_equal "$(<"${TEST_DIR}/stdout")" --child
  printf '\nBORG_ARCHIVE_NAME=dash\nBORG_PATHS=("source file")\n' >> "${CONFIG}"
  run_capture "${cmd[@]}" create --dry-run --list -- -file
  assert_status 0
  run_capture "${cmd[@]}" create --exclude
  [[ ${STATUS} != 0 ]]
  run_capture "${cmd[@]}" create -- -file
  assert_status 0
  run_capture "${cmd[@]}" extract --stdout dash -- -file
  assert_status 0
  cmp ./-file "${TEST_DIR}/stdout"
}
run_test test_real_arguments
