# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_readme_archive_name() {
  setup_real
  cd "${TEST_DIR}" || exit
  mkdir source
  printf 'control file\n' > source/control
  printf '%s\n' 'BORG_ARCHIVE_NAME="{hostname}-{now:%Y-%m-%dT%H:%M:%S}"' \
    'BORG_PATHS=(source)' 'BORG_OPTIONS_CREATE=(--one-file-system)' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create+prune+check
  assert_status 0
  local -a borg=("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase "BORG_REPO=${TEST_DIR}/repo" borg)
  local archive contents
  archive="$("${borg[@]}" list --short)"
  [[ ${archive} =~ ^.+-[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]]
  contents="$("${borg[@]}" list --short "::${archive}")"
  [[ ${contents} == *source/control* ]]
}
run_test test_readme_archive_name
