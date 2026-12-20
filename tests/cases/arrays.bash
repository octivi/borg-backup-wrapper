# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_sparse_arrays() {
  setup_mock
  cat >> "${CONFIG}" <<'CONFIG'
declare -a BORG_PATHS=([1]='path with spaces' [3]='*')
declare -a BORG_OPTIONS_CREATE=([1]=--one-file-system)
declare -a BORG_OPTIONS_PRUNE=([4]='--glob-archives=A *')
BORG_RSH='ssh -p 1234'
BORG_EXIT_CODES=modern
CONFIG
  run_capture "${TEST_ENV[@]}" MOCK_FAIL_COMMAND=check MOCK_STATUS=100 \
    "${WRAPPER}" -c "${CONFIG}" create+prune+check
  assert_status 100
  mock_args 1
  assert_equal "${ARGS[-2]}" 'path with spaces'
  assert_equal "${ARGS[-1]}" '*'
  local arg
  for arg in "${ARGS[@]}"; do if [[ ${arg} == --one-file-system ]]; then break; fi; done
  assert_equal "${arg}" --one-file-system
  mock_args 2
  for arg in "${ARGS[@]}"; do if [[ ${arg} == '--glob-archives=A *' ]]; then break; fi; done
  assert_equal "${arg}" '--glob-archives=A *'
  local call_dir
  call_dir="$(head -n 1 "${TEST_DIR}/calls/order")"
  assert_equal "$(<"${call_dir}/BORG_RSH")" 'ssh -p 1234'
  assert_equal "$(<"${call_dir}/BORG_EXIT_CODES")" modern
  assert_equal "$(<"${call_dir}/TMPDIR")" "${TEST_DIR}/tmp"
}
run_test test_sparse_arrays

test_scalar_and_empty_arrays() {
  setup_mock
  cat >> "${CONFIG}" <<'CONFIG'
BORG_PATHS='one path *'
BORG_OPTIONS_CREATE=()
BORG_OPTIONS_PRUNE=()
CONFIG
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create
  assert_status 0
  mock_args 1
  assert_equal "${ARGS[-1]}" 'one path *'
  printf '\nBORG_PATHS=()\n' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create
  assert_status 2
}
run_test test_scalar_and_empty_arrays
