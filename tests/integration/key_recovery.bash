# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_key_recovery() {
  setup_real
  cd "${TEST_DIR}" || exit
  printf '\nBORG_ENCRYPTION=keyfile-blake2\nBORG_KEYS_DIR=%q\n' "${TEST_DIR}/original-keys" >> "${CONFIG}"
  printf 'recover me\0\377\n' > known-file
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" init
  assert_status 0
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create known-file
  assert_status 0
  local archive
  archive="$("${TEST_ENV[@]}" "BORG_KEYS_DIR=${TEST_DIR}/original-keys" BORG_PASSPHRASE=test-passphrase borg list --short "${TEST_DIR}/repo")"
  [[ -n ${archive} ]]
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" get-key 'new key.export'
  assert_status 0

  # Reproduce the report format used by the old get-key implementation.
  {
    printf '%s\n' '--------------------------------------------------------------------------------'
    printf '%s\n' 'Repository ID: example' 'Location: example' 'Encrypted: Yes (keyfile BLAKE2b)'
    printf '%s\n' '--------------------------------------------------------------------------------'
    cat 'new key.export'
    printf '%s\n' '--------------------------------------------------------------------------------' 'BORG_PASSPHRASE test-passphrase'
    printf '%s\n' '--------------------------------------------------------------------------------'
  } > legacy-report.txt

  # Exercise the extraction instructions from the README itself.
  awk '/^# Extract the key block from a legacy report[.]$/ { copying = 1; next }
    copying && /^```$/ { exit }
    copying { print }' "${__my_dir}/../README.md" > recover.sh
  [[ -s recover.sh ]]
  bash recover.sh
  cmp -- 'new key.export' recovered-key.export
  assert_not_contains recovered-key.export test-passphrase
  local mode
  mode="$(stat -c '%a' recovered-key.export)"
  assert_equal "${mode}" 600

  local key_file recovery_base
  for key_file in 'new key.export' recovered-key.export; do
    recovery_base="$(mktemp -d "${TEST_DIR}/recovery.XXXXXXXX")"
    mkdir -- "${recovery_base}/keys" "${recovery_base}/restore"
    local -a recovery_env=("${TEST_ENV[@]}" "BORG_BASE_DIR=${recovery_base}"
      "BORG_KEYS_DIR=${recovery_base}/keys" BORG_PASSPHRASE=test-passphrase)
    run_capture "${recovery_env[@]}" borg info "${TEST_DIR}/repo"
    [[ ${STATUS} != 0 ]] || fail 'Repository accessible with empty key directory'
    run_capture "${recovery_env[@]}" borg key import "${TEST_DIR}/repo" "${key_file}"
    assert_status 0
    run_capture "${recovery_env[@]}" borg info "${TEST_DIR}/repo"
    assert_status 0
    (
      cd "${recovery_base}/restore" || exit
      run_capture "${recovery_env[@]}" borg extract "${TEST_DIR}/repo::${archive}"
      assert_status 0
      cmp -- "${TEST_DIR}/known-file" known-file
    )
  done
}

run_test test_key_recovery
