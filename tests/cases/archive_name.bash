# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

test_archive_name() {
  setup_mock
  local name expected call=0 target arg
  local default_name='{now:%Y-%m-%dT%H:%M:%S}'
  local readme_name='{hostname}-{now:%Y-%m-%dT%H:%M:%S}'
  for name in unset '' constant "${readme_name}"; do
    if [[ ${name} != unset ]]; then
      printf 'BORG_ARCHIVE_NAME=%q\n' "${name}" >> "${CONFIG}"
    fi
    call=$((call + 1))
    run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" create source
    assert_status 0
    mock_args "${call}"
    case "${name}" in
      unset|'') expected="::${default_name}" ;;
      *) expected="::${name}" ;;
    esac
    target=''
    for arg in "${ARGS[@]}"; do
      if [[ ${arg} == ::* ]]; then
        [[ -z ${target} ]] || fail 'Multiple archive targets'
        target="${arg}"
      fi
    done
    assert_equal "${target}" "${expected}"
  done
}
run_test test_archive_name
