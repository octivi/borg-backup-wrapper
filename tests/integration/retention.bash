# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

create_retention_archive() {
  local name="$1" hour="$2" day
  day="$(date -u -d yesterday +%F)"
  run_capture "${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase borg create \
    "--timestamp=${day}T${hour}:00:00" "${TEST_DIR}/repo::${name}" source
  assert_status 0
}

test_retention_period() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf 'retained backup\n' > source
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  create_retention_archive A-1 08
  create_retention_archive A-2 09
  create_retention_archive A-3 10
  run_capture "${TEST_ENV[@]}" BORG_KEEP_WITHIN=30d "${WRAPPER}" -c "${CONFIG}" prune --dry-run
  assert_status 0
  assert_not_contains "${TEST_DIR}/stderr" 'Would prune:'
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune --dry-run --keep-daily=1
  assert_status 0
  grep -Eq 'Would prune:.*A-1' "${TEST_DIR}/stderr" || fail 'Daily rule did not select oldest archive'
  grep -Eq 'Would prune:.*A-2' "${TEST_DIR}/stderr" || fail 'Daily rule did not select middle archive'
  if grep -Eq 'Would prune:.*A-3' "${TEST_DIR}/stderr"; then
    fail 'Daily rule selected newest archive'
  fi
  local actual
  actual="$("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase borg list --short "${TEST_DIR}/repo")"
  assert_equal "${actual}" $'A-1\nA-2\nA-3'
}

run_test test_retention_period
