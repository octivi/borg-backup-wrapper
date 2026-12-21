# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

assert_cycle_argument() {
  local expected="$1" arg
  for arg in "${ARGS[@]}"; do
    if [[ ${arg} == "${expected}" ]]; then return 0; fi
  done
  fail "Missing cycle argument: ${expected}"
}

assert_no_cycle_argument() {
  local unexpected="$1" arg
  for arg in "${ARGS[@]}"; do
    [[ ${arg} != "${unexpected}" ]] || fail "Unexpected cycle argument: ${unexpected}"
  done
}

test_cycle_arguments() {
  setup_mock
  cat >> "${CONFIG}" <<'CONFIG'
BORG_ARCHIVE_NAME=constant
BORG_PATHS=('configured path')
BORG_OPTIONS_CREATE=(--one-file-system --exclude 'excluded path')
BORG_OPTIONS_PRUNE=(--glob-archives='A *' --keep-daily -1)
CONFIG
  local cycle mode count stage call
  local -a dry_args=() paths=() stages=()
  for cycle in create+prune create+prune+check prune+check; do
    case "${cycle}" in
      create+prune) stages=(create prune); paths=('source with spaces' -- '-literal') ;;
      create+prune+check) stages=(create prune check); paths=('source with spaces' -- '-literal') ;;
      prune+check) stages=(prune check); paths=() ;;
      *) fail 'Unexpected cycle' ;;
    esac
    for mode in normal -n --dry-run; do
      dry_args=()
      if [[ ${mode} != normal ]]; then dry_args=("${mode}"); fi
      rm -f -- "${TEST_DIR}/calls/order"
      run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" "${cycle}" "${dry_args[@]}" "${paths[@]}"
      assert_status 0
      count="$(wc -l < "${TEST_DIR}/calls/order")"
      assert_equal "${count}" "${#stages[@]}"
      call=0
      for stage in "${stages[@]}"; do
        call=$((call + 1))
        mock_args "${call}"
        assert_equal "${ARGS[0]}" "${stage}"
        case "${stage}" in
          create)
            assert_equal "${ARGS[-5]}" --
            assert_equal "${ARGS[-4]}" ::constant
            assert_equal "${ARGS[-3]}" 'configured path'
            assert_equal "${ARGS[-2]}" 'source with spaces'
            assert_equal "${ARGS[-1]}" '-literal'
            assert_cycle_argument --one-file-system
            assert_cycle_argument 'excluded path'
            ;;
          prune|check)
            assert_equal "${ARGS[-2]}" --
            assert_equal "${ARGS[-1]}" ::
            assert_no_cycle_argument 'source with spaces'
            assert_no_cycle_argument 'configured path'
            assert_no_cycle_argument '-literal'
            if [[ ${stage} == prune ]]; then
              assert_cycle_argument '--glob-archives=A *'
              assert_cycle_argument -1
            fi
            ;;
          *) fail 'Unexpected stage' ;;
        esac
        if [[ ${stage} == check ]]; then
          assert_no_cycle_argument --dry-run
        elif [[ ${mode} == normal ]]; then
          assert_no_cycle_argument --dry-run
          assert_cycle_argument --stats
        else
          assert_cycle_argument --dry-run
          assert_no_cycle_argument --stats
        fi
      done
    done
  done
}
run_test test_cycle_arguments

test_cycle_preflight() {
  setup_mock
  local bad settings
  local -a command=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}")
  for bad in --help -h; do
    run_capture "${command[@]}" create+prune "${bad}"
    assert_status 0
    assert_contains "${TEST_DIR}/stderr" 'Usage:'
    [[ ! -e ${TEST_DIR}/calls/order ]]
  done
  for bad in -vn -nv -hn --dry-r --hel --unknown; do
    run_capture "${command[@]}" create+prune "${bad}" source
    assert_status 2
    [[ ! -e ${TEST_DIR}/calls/order ]]
  done
  run_capture "${command[@]}" prune+check 'unexpected path'
  assert_status 2
  run_capture "${command[@]}" prune+check -- --help
  assert_status 2
  [[ ! -e ${TEST_DIR}/calls/order ]]

  cp -- "${CONFIG}" "${TEST_DIR}/base-config"
  for settings in \
    'BORG_OPTIONS_CREATE=(--help)' \
    'BORG_OPTIONS_CREATE=(-h)' \
    'BORG_OPTIONS_CREATE=(--hel)' \
    'BORG_OPTIONS_CREATE=(--dry-run)' \
    'BORG_OPTIONS_CREATE=(-n)' \
    'BORG_OPTIONS_CREATE=(-vn)' \
    'BORG_OPTIONS_CREATE=(-pvnh)' \
    'BORG_OPTIONS_CREATE=(--dry-r)' \
    'BORG_OPTIONS_CREATE=(--exclude --help)' \
    'BORG_OPTIONS_CREATE=(--exclude --dry-run)' \
    'BORG_OPTIONS_PRUNE=(--help)' \
    'BORG_OPTIONS_PRUNE=(--dry-run)' \
    'BORG_OPTIONS_PRUNE=(-vn)' \
    'BORG_OPTIONS_PRUNE=(--dry-r)' \
    'BORG_OPTIONS_PRUNE=(other-repo)' \
    'BORG_OPTIONS_PRUNE=(-- other-repo)' \
    'BORG_OPTIONS_PRUNE=(--keep-daily)' \
    'BORG_OPTIONS_PRUNE=(--keep-daily --help)' \
    'BORG_OPTIONS_PRUNE=(--unknown)' \
    'BORG_KEEP_WITHIN=0d' \
    'BORG_KEEP_WITHIN=00H' \
    'BORG_OPTIONS_PRUNE=(--keep-daily=0)' \
    'BORG_OPTIONS_PRUNE=(--keep-within 00H)' \
    'BORG_OPTIONS_PRUNE=(--prefix=A- --glob-archives=A-*)' \
    'BORG_OPTIONS_PRUNE=(-P A- -a A-*)' \
    'BORG_OPTIONS_PRUNE=(--glob-archives=A-* -a A-*)' \
    'BORG_OPTIONS_PRUNE=(--prefix=A- --prefix A-)'; do
    cp -- "${TEST_DIR}/base-config" "${CONFIG}"
    printf '%s\n' "${settings}" >> "${CONFIG}"
    run_capture "${command[@]}" create+prune+check source
    assert_status 2
    [[ ! -e ${TEST_DIR}/calls/order ]]
  done
}
run_test test_cycle_preflight

test_cycle_errors() {
  setup_mock
  printf 'set +e\nset +u\nset +o pipefail\n' >> "${CONFIG}"
  local cycle stage status expected count call
  local -a stages=() cycle_paths=()
  for cycle in create+prune create+prune+check prune+check; do
    IFS=+ read -r -a stages <<< "${cycle}"
    cycle_paths=()
    if [[ ${stages[0]} == create ]]; then cycle_paths=(source); fi
    for expected in "${!stages[@]}"; do
      stage="${stages[expected]}"
      for status in 1 2 73; do
        rm -f -- "${TEST_DIR}/calls/order" "${TEST_DIR}/base/logs/job.log"
        run_capture "${TEST_ENV[@]}" BORG_LOG_FILE=job.log MOCK_FAIL_COMMAND="${stage}" MOCK_STATUS="${status}" \
          "${WRAPPER}" -c "${CONFIG}" "${cycle}" "${cycle_paths[@]}"
        assert_status "${status}"
        count="$(wc -l < "${TEST_DIR}/calls/order")"
        assert_equal "${count}" "$((expected + 1))"
        for (( call=0; call<=expected; call++ )); do
          mock_args "$((call + 1))"
          assert_equal "${ARGS[0]}" "${stages[call]}"
          assert_contains "${TEST_DIR}/base/logs/job.log" "Command: ${stages[call]}"
        done
        assert_contains "${TEST_DIR}/stderr" "Exit code: ${status}"
        assert_contains "${TEST_DIR}/base/logs/job.log" "Exit code: ${status}"
      done
    done
    rm -f -- "${TEST_DIR}/calls/order"
    run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" "${cycle}" "${cycle_paths[@]}"
    assert_status 0
    count="$(wc -l < "${TEST_DIR}/calls/order")"
    assert_equal "${count}" "${#stages[@]}"
  done
}
run_test test_cycle_errors

test_cycle_log_failure() {
  setup_mock
  printf 'set +e\n' >> "${CONFIG}"
  mkdir -p -- "${TEST_DIR}/base/logs"
  dd if=/dev/zero of="${TEST_DIR}/base/logs/full.log" bs=1024 count=1 status=none
  run_capture "${TEST_ENV[@]}" BORG_LOG_FILE=full.log /bin/bash -c \
    'trap "" XFSZ; ulimit -f 1; exec "$@"' bash "${WRAPPER}" -c "${CONFIG}" create+prune+check source
  assert_status 1
  assert_contains "${TEST_DIR}/stderr" 'Borg succeeded, but writing the log summary failed'
  local count
  count="$(wc -l < "${TEST_DIR}/calls/order")"
  assert_equal "${count}" 1
  mock_args 1
  assert_equal "${ARGS[0]}" create
}
run_test test_cycle_log_failure

test_cycle_stdin_paths() {
  setup_mock
  printf 'BORG_OPTIONS_CREATE=(--paths-from-stdin)\n' >> "${CONFIG}"
  local cycle delimiter call_dir
  for cycle in create+prune create+prune+check; do
    for delimiter in newline nul custom; do
      case "${delimiter}" in
        newline) printf 'BORG_OPTIONS_CREATE=(--paths-from-stdin)\n' >> "${CONFIG}"; printf '\n\n' > "${TEST_DIR}/empty-list" ;;
        nul) printf '%s\n' 'BORG_OPTIONS_CREATE=(--paths-from-stdin --paths-delimiter "\0")' >> "${CONFIG}"; printf '\0\0' > "${TEST_DIR}/empty-list" ;;
        custom) printf '%s\n' 'BORG_OPTIONS_CREATE=(--paths-from-stdin --paths-delimiter=::)' >> "${CONFIG}"; printf '::::' > "${TEST_DIR}/empty-list" ;;
        *) fail 'Unexpected path delimiter' ;;
      esac
      run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" "${cycle}" < /dev/null
      assert_status 2
      assert_contains "${TEST_DIR}/stderr" 'Empty source path list'
      [[ ! -e ${TEST_DIR}/calls/order ]]
      run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" "${cycle}" < "${TEST_DIR}/empty-list"
      assert_status 2
      [[ ! -e ${TEST_DIR}/calls/order ]]
    done
  done

  printf '%s\n' 'BORG_OPTIONS_CREATE=(--paths-from-stdin --paths-delimiter="\0")' >> "${CONFIG}"
  printf 'path with spaces\0path\nwith newline\0last' > "${TEST_DIR}/paths"
  run_capture "${TEST_ENV[@]}" MOCK_READ_STDIN=create "${WRAPPER}" -c "${CONFIG}" create+prune+check < "${TEST_DIR}/paths"
  assert_status 0
  call_dir="$(head -n 1 "${TEST_DIR}/calls/order")"
  cmp "${TEST_DIR}/paths" "${call_dir}/stdin"
  mock_args 2
  assert_equal "${ARGS[0]}" prune
  mock_args 3
  assert_equal "${ARGS[0]}" check
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create < /dev/null
  assert_status 0
  printf 'BORG_OPTIONS_CREATE=()\n' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune - < /dev/null
  assert_status 0
}
run_test test_cycle_stdin_paths
