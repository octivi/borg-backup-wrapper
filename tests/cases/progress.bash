# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

assert_progress_count() {
  local expected="$1" arg count=0
  for arg in "${ARGS[@]}"; do
    case "${arg}" in
      --progress|-p) count=$((count + 1)) ;;
      *) ;;
    esac
  done
  assert_equal "${count}" "${expected}"
}

assert_progress_argument() {
  local expected="$1" arg
  for arg in "${ARGS[@]}"; do
    if [[ ${arg} == "${expected}" ]]; then return 0; fi
  done
  fail "Missing argument: ${expected}"
}

# script supplies a terminal to the child even when the runner captures output.
run_progress_pty() {
  local redirection="$1" command
  shift
  printf -v command '%q ' "$@"
  command+="${redirection}"
  run_capture "${TEST_ENV[@]}" SHELL=/bin/bash script -qec "${command}" /dev/null < /dev/null
}

test_progress_modes() {
  setup_mock
  local stage call=0 flag
  local -a command=() target=()
  local redirect
  printf -v redirect '%q' "${TEST_DIR}/redirected"
  for stage in compact check extract; do
    command=("${WRAPPER}" -c "${CONFIG}" "${stage}")
    target=()
    if [[ ${stage} == extract ]]; then target=(::A); fi

    run_capture "${TEST_ENV[@]}" "${command[@]}" "${target[@]}"
    assert_status 0
    call=$((call + 1))
    mock_args "${call}"
    assert_progress_count 0

    run_progress_pty '' "${command[@]}" "${target[@]}"
    assert_status 0
    call=$((call + 1))
    mock_args "${call}"
    assert_progress_count 1

    # The decision follows stderr, independently of stdout.
    run_progress_pty "2>${redirect}" "${command[@]}" "${target[@]}"
    assert_status 0
    call=$((call + 1))
    mock_args "${call}"
    assert_progress_count 0
    run_progress_pty "> ${redirect}" "${command[@]}" "${target[@]}"
    assert_status 0
    call=$((call + 1))
    mock_args "${call}"
    assert_progress_count 1

    for flag in --warning --error --critical; do
      run_progress_pty '' "${command[@]}" "${flag}" "${target[@]}"
      assert_status 0
      call=$((call + 1))
      mock_args "${call}"
      assert_progress_count 0
      assert_progress_argument "${flag}"
    done

    run_progress_pty '' "${command[@]}" --warning --verbose "${target[@]}"
    assert_status 0
    call=$((call + 1))
    mock_args "${call}"
    assert_progress_count 1
    run_progress_pty '' "${command[@]}" --warning --progress "${target[@]}"
    assert_status 0
    call=$((call + 1))
    mock_args "${call}"
    assert_progress_count 1

    for flag in --progress -p; do
      run_capture "${TEST_ENV[@]}" "${command[@]}" "${flag}" "${target[@]}"
      assert_status 0
      call=$((call + 1))
      mock_args "${call}"
      assert_progress_count 1
      run_progress_pty '' "${command[@]}" "${flag}" "${target[@]}"
      assert_status 0
      call=$((call + 1))
      mock_args "${call}"
      assert_progress_count 1
    done
  done

  # A dash-prefixed path is an operand, even when it resembles a log level.
  run_progress_pty '' "${WRAPPER}" -c "${CONFIG}" extract ::A -- --warning
  assert_status 0
  call=$((call + 1))
  mock_args "${call}"
  assert_progress_count 1
  assert_equal "${ARGS[-1]}" --warning
}
run_test test_progress_modes

test_progress_warning_status() {
  setup_mock
  run_capture "${TEST_ENV[@]}" MOCK_FAIL_COMMAND=compact MOCK_STATUS=100 MOCK_STDERR='mock warning' \
    "${WRAPPER}" -c "${CONFIG}" compact --progress
  assert_status 100
  assert_contains "${TEST_DIR}/stderr" 'mock warning'
  mock_args 1
  assert_progress_count 1
}
run_test test_progress_warning_status
