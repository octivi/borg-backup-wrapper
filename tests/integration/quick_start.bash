# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-FileContributor: Marcin Engelmann <mengelmann@octivi.com>
# SPDX-License-Identifier: MIT

test_quick_start() {
  setup_real
  local project="${WRAPPER%/*}"
  mkdir -- "${TEST_DIR}/checkout"
  cd -- "${TEST_DIR}/checkout" || exit
  cp -- "${project}/borg-backup.conf.example" .
  ln -s -- "${WRAPPER}" borg-backup

  # Run the actual README example, with a fictional passphrase on stdin.
  awk '
    /^## Quick start$/ { quick = 1 }
    quick && /^```bash$/ { code = 1; next }
    code && /^```$/ { exit }
    code { print }
  ' "${project}/README.md" > quick-start.bash
  [[ -s quick-start.bash ]] || fail 'Quick start example is missing'
  printf 'example-passphrase\n' > "${TEST_DIR}/passphrase"
  run_capture "${TEST_ENV[@]}" bash quick-start.bash < "${TEST_DIR}/passphrase"
  assert_status 0

  local -a examples=("${TEST_DIR}/tmp"/borg-demo.*)
  assert_equal "${#examples[@]}" 1
  local work_dir="${examples[0]}"
  [[ -d ${work_dir}/repository && -d ${work_dir}/state ]]
  cmp -- "${work_dir}/source/file with space" "${work_dir}/restore/source/file with space"
  [[ -f ${work_dir}/restore/source/skipped/.NOBACKUP ]]
  [[ ! -e ${work_dir}/restore/source/ignored && ! -e ${work_dir}/restore/source/skipped/ignored ]]
  assert_contains "${TEST_DIR}/stdout" 'Demo repository and restored files:'
}
run_test test_quick_start

# Exercise the exact README passcommand example, including a HOME path with spaces.
test_documented_passcommand() {
  setup_real
  local home_dir="${TEST_DIR}/home with spaces"
  mkdir -p -- "${home_dir}/.config/borg"
  (umask 077; printf '%s\n' test-passphrase > "${home_dir}/.config/borg/passphrase")
  local -a command=("${TEST_ENV[@]}" "HOME=${home_dir}" "${WRAPPER}" -c "${CONFIG}")
  run_capture "${command[@]}" init
  assert_status 0

  printf '\nunset BORG_PASSPHRASE\n' >> "${CONFIG}"
  grep '^BORG_PASSCOMMAND=' "${WRAPPER%/*}/README.md" >> "${CONFIG}"
  run_capture "${command[@]}" info
  assert_status 0
}
run_test test_documented_passcommand
