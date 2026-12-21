# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_argument_boundaries() {
  setup_mock
  local -a cmd=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}")
  run_capture "${cmd[@]}" list --short
  assert_status 0
  mock_args 1
  assert_equal "${ARGS[-1]}" ::
  run_capture "${cmd[@]}" info 'archive name'
  assert_status 0
  mock_args 2
  assert_equal "${ARGS[-1]}" '::archive name'
  run_capture "${cmd[@]}" extract --stdout ::name 'path *'
  assert_status 0
  mock_args 3
  assert_equal "${ARGS[-2]}" ::name
  assert_equal "${ARGS[-1]}" 'path *'
  run_capture "${cmd[@]}" with-lock :: printf '%s' '--own-option'
  assert_status 0
  mock_args 4
  assert_equal "${ARGS[-4]}" ::
  assert_equal "${ARGS[-3]}" printf
  assert_equal "${ARGS[-2]}" '%s'
  assert_equal "${ARGS[-1]}" --own-option
  run_capture "${cmd[@]}" create --paths-from-stdin
  assert_status 0
  mock_args 5
  assert_equal "${ARGS[-2]}" --
  run_capture "${cmd[@]}" create --dry-run
  assert_status 2
  run_capture "${cmd[@]}" extract --stdout
  assert_status 2
  run_capture "${cmd[@]}" with-lock ::
  assert_status 2
  run_capture "${cmd[@]}" check other::name
  assert_status 2
  run_capture "${cmd[@]}" list other::name
  assert_status 2
  run_capture "${cmd[@]}" prune other
  assert_status 2
  printf '\nBORG_PATHS=("configured path")\n' >> "${CONFIG}"
  run_capture "${cmd[@]}" create --dry-run --list 'src/file' -- -file
  assert_status 0
  mock_args 6
  assert_equal "${ARGS[-3]}" 'configured path'
  assert_equal "${ARGS[-2]}" src/file
  assert_equal "${ARGS[-1]}" -file
}
run_test test_argument_boundaries

test_invalid_archive_targets() {
  setup_mock
  local command invalid
  for command in extract info list; do
    for invalid in $'A\n' $'\n' $'::\n' $'A\n\n' $'A\r' $'A\nB'; do
      run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" "${command}" "${invalid}"
      assert_status 2
      [[ ! -e ${TEST_DIR}/calls/order ]]
    done
  done
}
run_test test_invalid_archive_targets
