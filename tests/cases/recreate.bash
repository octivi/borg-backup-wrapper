# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_recreate_scope() {
  setup_mock
  printf '%s\n' 'BORG_OPTIONS_CREATE=(--one-file-system --exclude=historical)' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate
  assert_status 2
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate --dry-run
  assert_status 2
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate 'other::A'
  assert_status 2
  local invalid
  for invalid in $'A\n' $'\n' $'::\n' $'A\n\n' $'A\r' $'A\nB'; do
    run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate --dry-run "${invalid}"
    assert_status 2
    [[ ! -e ${TEST_DIR}/calls/order ]]
  done
  [[ ! -e ${TEST_DIR}/calls/order ]]

  printf '%s\n' 'BORG_OPTIONS_RECREATE=("--exclude=history with space")' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate --dry-run 'archive with space'
  assert_status 0
  mock_args 1
  local -a expected=(recreate --show-rc --compression lz4 --recompress=if-different '--exclude=history with space' --dry-run -- '::archive with space')
  assert_equal "${#ARGS[@]}" "${#expected[@]}"
  local index
  for index in "${!expected[@]}"; do
    assert_equal "${ARGS[index]}" "${expected[index]}"
  done

  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate --dry-run ::
  assert_status 0
  mock_args 2
  assert_equal "${ARGS[-1]}" ::
}
run_test test_recreate_scope
