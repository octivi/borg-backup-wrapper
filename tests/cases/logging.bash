# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_log_append() {
  setup_mock
  local log_dir="${TEST_DIR}/private/logs" log_file mode
  log_file="${log_dir}/job.log"
  printf 'BORG_LOG_DIR=%q\nBORG_LOG_FILE=job.log\nBORG_PATHS=(source)\n' "${log_dir}" >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune+check
  assert_status 0
  assert_contains "${log_file}" 'Command: create'
  assert_contains "${log_file}" 'Command: prune'
  assert_contains "${log_file}" 'Command: check'
  [[ ! -e ${TEST_DIR}/base/logs ]]
  local path
  for path in "${TEST_DIR}/private" "${log_dir}"; do
    mode="$(stat -c '%a' -- "${path}")"
    assert_equal "${mode}" 700
  done
  mode="$(stat -c '%a' -- "${log_file}")"
  assert_equal "${mode}" 600

  chmod 644 "${log_file}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list
  assert_status 0
  assert_contains "${log_file}" 'Command: create'
  assert_contains "${log_file}" 'Command: list'
  mode="$(stat -c '%a' -- "${log_file}")"
  assert_equal "${mode}" 600
}

test_log_collision() {
  setup_mock
  cat > "${TEST_DIR}/bin/date" <<'MOCK'
#!/bin/bash
printf 'fixed-date\n'
MOCK
  chmod +x "${TEST_DIR}/bin/date"
  local -a command=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list)
  "${command[@]}" > "${TEST_DIR}/first.out" 2> "${TEST_DIR}/first.err" &
  local first_pid=$!
  "${command[@]}" > "${TEST_DIR}/second.out" 2> "${TEST_DIR}/second.err" &
  local second_pid=$!
  wait "${first_pid}"
  wait "${second_pid}"
  local count
  count="$(grep -cF 'Command: list' "${TEST_DIR}/base/logs/fixed-date-list.log")"
  assert_equal "${count}" 2
}

test_log_targets() {
  setup_mock
  local log_dir="${TEST_DIR}/base/logs" path
  mkdir -p -- "${log_dir}"
  printf 'original' > "${TEST_DIR}/control"
  ln -s -- "${TEST_DIR}/control" "${log_dir}/symlink"
  ln -- "${TEST_DIR}/control" "${log_dir}/hardlink"
  ln -s -- "${TEST_DIR}/missing" "${log_dir}/dangling"
  mkdir -- "${log_dir}/directory"
  mkfifo -- "${log_dir}/fifo"
  for path in ../control symlink hardlink dangling directory fifo . .. ''; do
    run_capture "${TEST_ENV[@]}" "BORG_LOG_FILE=${path}" "${WRAPPER}" -c "${CONFIG}" list
    [[ ${STATUS} != 0 ]] || fail "Invalid log target accepted: ${path}"
    [[ ! -e ${TEST_DIR}/calls/order ]] || fail 'Borg invoked with an invalid log target'
  done
  assert_equal "$(<"${TEST_DIR}/control")" original
  [[ ! -e ${TEST_DIR}/missing ]]

  printf 'not a directory' > "${TEST_DIR}/bad-directory"
  run_capture "${TEST_ENV[@]}" "BORG_LOG_DIR=${TEST_DIR}/bad-directory" "${WRAPPER}" -c "${CONFIG}" list
  [[ ${STATUS} != 0 ]] || fail 'Invalid log directory accepted'
  [[ ! -e ${TEST_DIR}/calls/order ]]
  if (( EUID != 0 )); then
    printf 'untouched' > "${log_dir}/read-only"
    chmod 400 "${log_dir}/read-only"
    run_capture "${TEST_ENV[@]}" BORG_LOG_FILE=read-only "${WRAPPER}" -c "${CONFIG}" list
    [[ ${STATUS} != 0 ]] || fail 'Unwritable log target accepted'
    [[ ! -e ${TEST_DIR}/calls/order ]]
    assert_equal "$(<"${log_dir}/read-only")" untouched
  fi
}

test_log_write_failure() {
  setup_mock
  local log_dir="${TEST_DIR}/base/logs" log_file
  mkdir -p -- "${log_dir}"
  log_file="${log_dir}/full.log"
  dd if=/dev/zero of="${log_file}" bs=1024 count=1 status=none
  local -a command=("${TEST_ENV[@]}" BORG_LOG_FILE=full.log /bin/bash -c
    'trap "" XFSZ; ulimit -f 1; exec "$@"' bash "${WRAPPER}" -c "${CONFIG}" list)
  run_capture "${command[@]}"
  [[ ${STATUS} != 0 ]] || fail 'Log write failure returned success'
  mock_args 1
  assert_equal "${ARGS[0]}" list
  assert_contains "${TEST_DIR}/stderr" 'Borg succeeded, but writing the log summary failed'

  run_capture "${TEST_ENV[@]}" BORG_LOG_FILE=full.log MOCK_FAIL_COMMAND=list MOCK_STATUS=73 /bin/bash -c \
    'trap "" XFSZ; ulimit -f 1; exec "$@"' bash "${WRAPPER}" -c "${CONFIG}" list
  assert_status 73
  mock_args 2
  assert_equal "${ARGS[0]}" list
  assert_contains "${TEST_DIR}/stderr" 'Writing the log summary also failed'
}

test_log_umask() {
  setup_mock
  mv -- "${TEST_DIR}/bin/borg" "${TEST_DIR}/bin/borg-mock"
  cat > "${TEST_DIR}/bin/borg" <<'MOCK'
#!/bin/bash
umask > "${MOCK_CALLS}/umask"
exec "${0}-mock" "$@"
MOCK
  chmod +x "${TEST_DIR}/bin/borg"
  umask 002
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list
  assert_status 0
  assert_equal "$(<"${TEST_DIR}/calls/umask")" 0002
}

test_log_disabled() {
  setup_mock
  printf '\nunset BORG_BASE_DIR BORG_LOG_DIR\n' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" list
  assert_status 0
  assert_contains "${TEST_DIR}/stderr" 'Command: list'
  [[ ! -e ${TEST_DIR}/base/logs ]]
}

run_test test_log_append
run_test test_log_collision
run_test test_log_targets
run_test test_log_write_failure
run_test test_log_disabled
run_test test_log_umask
