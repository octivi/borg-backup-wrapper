# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_recreate_contents() {
  setup_real
  cd "${TEST_DIR}" || exit
  mkdir source restored
  printf 'historical contents\0\n' > source/historical
  printf 'current contents\0\n' > source/current
  local -a borg=("${TEST_ENV[@]}" BORG_PASSPHRASE=test-passphrase "BORG_REPO=${TEST_DIR}/repo" borg)
  "${borg[@]}" init --encryption=repokey-blake2
  "${borg[@]}" create --compression=lz4 ::archive source
  local paths
  paths="$("${borg[@]}" list --format '{path}{NL}' ::archive)"
  printf '%s\n' 'BORG_OPTIONS_CREATE=(--one-file-system --exclude=source/historical)' 'BORG_COMPRESSION=zstd,6' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate --dry-run ::archive
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate ::archive
  assert_status 0
  local new_paths
  new_paths="$("${borg[@]}" list --format '{path}{NL}' ::archive)"
  assert_equal "${new_paths}" "${paths}"
  ( cd restored || exit; "${borg[@]}" extract ::archive )
  cmp source/historical restored/source/historical
  cmp source/current restored/source/current

  printf '%s\n' 'BORG_OPTIONS_RECREATE=(--exclude=source/historical)' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" recreate --dry-run --list --verbose ::archive
  assert_status 0
  # Borg's diagnostic stream is passed through directly after BB-05.
  cat "${TEST_DIR}/stdout" "${TEST_DIR}/stderr" > "${TEST_DIR}/simulation"
  assert_contains "${TEST_DIR}/simulation" 'x source/historical'
  new_paths="$("${borg[@]}" list --format '{path}{NL}' ::archive)"
  assert_equal "${new_paths}" "${paths}"
}
run_test test_recreate_contents
