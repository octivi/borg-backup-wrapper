# shellcheck shell=bash
# The test runner supplies these variables and consumes captured status.
# shellcheck disable=SC2034,SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-FileContributor: Marcin Engelmann <mengelmann@octivi.com>
# SPDX-License-Identifier: MIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

cleanup_tests() {
  local status=$?
  rm -rf -- "${TEST_ROOT}"
  if (( status != 0 )); then
    printf 'FAIL: %s (status %s)\n' "${current_test}" "${status}" >&2
  fi
}

run_test() {
  current_test="${1#test_}"
  printf '==> %s\n' "${current_test}"
  local TEST_DIR="${TEST_ROOT}/${current_test}"
  mkdir -- "${TEST_DIR}"
  ( "$1" )
  current_test=''
}

setup_env() {
  mkdir -p -- "${TEST_DIR}"/{home,tmp,base,bin,calls}
  CONFIG="${TEST_DIR}/config"
  printf 'BORG_REPO=%q\nBORG_PASSPHRASE=test-passphrase\nBORG_BASE_DIR=%q\n' \
    "${TEST_DIR}/repo" "${TEST_DIR}/base" > "${CONFIG}"
  TEST_ENV=(env -i "HOME=${TEST_DIR}/home" "TMPDIR=${TEST_DIR}/tmp"
    "BORG_BASE_DIR=${TEST_DIR}/base" "PATH=${TEST_DIR}/bin:/usr/bin:/bin"
    "MOCK_CALLS=${TEST_DIR}/calls" LC_ALL=C NO_COLOR=1)
}

setup_mock() {
  setup_env
  cp -- "${FIXTURES}/borg" "${TEST_DIR}/bin/borg"
}

setup_real() {
  setup_env
  ln -s -- "${real_borg}" "${TEST_DIR}/bin/borg"
}

run_capture() {
  STATUS=0
  "$@" > "${TEST_DIR}/stdout" 2> "${TEST_DIR}/stderr" || STATUS=$?
}

assert_equal() {
  [[ $1 == "$2" ]] || fail "Expected '$2', got '$1'"
}

assert_status() {
  if [[ ${STATUS} != "$1" ]]; then
    cat "${TEST_DIR}/stderr" >&2
    fail "Expected status $1, got ${STATUS}"
  fi
}

assert_contains() {
  grep -aFq -- "$2" "$1" || fail "Missing '$2' in $1"
}

assert_not_contains() {
  if grep -aFq -- "$2" "$1"; then
    fail "Unexpected '$2' in $1"
  fi
}

mock_args() {
  local call_dir
  call_dir="$(sed -n "${1}p" "${TEST_DIR}/calls/order")"
  [[ -n ${call_dir} ]] || fail "Missing call $1"
  mapfile -d '' -t ARGS < "${call_dir}/args"
}
