# shellcheck shell=bash
# shellcheck disable=SC2154
# SPDX-FileCopyrightText: 2026  IMAGIN sp. z o.o.
# SPDX-License-Identifier: MIT

assert_retention() {
  mock_args "$1"
  shift
  local -a actual=()
  local index arg
  for (( index=0; index<${#ARGS[@]}; index++ )); do
    arg="${ARGS[index]}"
    case "${arg}" in
      --keep-*=*) actual+=("${arg}") ;;
      --keep-*|-H|-d|-w|-m|-y)
        index=$((index + 1))
        actual+=("${arg}=${ARGS[index]}")
        ;;
      *) ;;
    esac
  done
  assert_equal "${#actual[@]}" "$#"
  local expected value found
  for expected in "$@"; do
    found=false
    for value in "${actual[@]}"; do
      if [[ ${value} == "${expected}" ]]; then found=true; fi
    done
    ${found} || fail "Retention rule missing: ${expected}"
  done
}

test_retention_defaults() {
  setup_mock
  local -a command=("${WRAPPER}" -c "${CONFIG}" prune)
  run_capture "${TEST_ENV[@]}" "${command[@]}"
  assert_status 0
  assert_retention 1 --keep-hourly=168 --keep-daily=30 --keep-weekly=52 --keep-monthly=24 --keep-yearly=5
  run_capture "${TEST_ENV[@]}" BORG_KEEP_WITHIN=30d "${command[@]}"
  assert_status 0
  assert_retention 2 --keep-within=30d
  run_capture "${TEST_ENV[@]}" BORG_KEEP_DAILY=0 "${command[@]}"
  assert_status 0
  assert_retention 3 --keep-hourly=168 --keep-daily=0 --keep-weekly=52 --keep-monthly=24 --keep-yearly=5
  run_capture "${TEST_ENV[@]}" BORG_KEEP_DAILY=-1 "${command[@]}"
  assert_status 0
  assert_retention 4 --keep-hourly=168 --keep-daily=-1 --keep-weekly=52 --keep-monthly=24 --keep-yearly=5
  run_capture "${TEST_ENV[@]}" BORG_KEEP_WITHIN=30d BORG_KEEP_DAILY=0 "${command[@]}"
  assert_status 0
  assert_retention 5 --keep-within=30d
}

test_retention_manual() {
  setup_mock
  local -a command=("${WRAPPER}" -c "${CONFIG}" prune)
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-last=3 --keep-daily 7 ::
  assert_status 0
  assert_retention 1 --keep-last=3 --keep-daily=7
  assert_equal "${ARGS[-1]}" ::
  printf '\nBORG_OPTIONS_PRUNE=("--glob-archives=A-*" --keep-within 30d)\n' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-weekly=2
  assert_status 0
  assert_retention 2 --keep-within=30d --keep-weekly=2
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune+check
  assert_status 0
  assert_retention 3 --keep-within=30d
  mock_args 4
  assert_equal "${ARGS[0]}" check
}

test_retention_aliases() {
  setup_mock
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune -H 2 --keep-daily -1
  assert_status 0
  assert_retention 1 -H=2 --keep-daily=-1
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune -H 2 --keep-hourly=1
  [[ ${STATUS} != 0 ]] || fail 'Duplicate short alias accepted'
  run_capture "${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune --keep-13weekly=1 --keep-3monthly=2
  [[ ${STATUS} != 0 ]] || fail 'Incompatible quarterly strategies accepted'
}

test_retention_invalid() {
  setup_mock
  local -a command=("${WRAPPER}" -c "${CONFIG}" prune)
  local setting
  for setting in BORG_KEEP_DAILY= BORG_KEEP_DAILY=bad BORG_KEEP_WITHIN= BORG_KEEP_WITHIN=bad; do
    run_capture "${TEST_ENV[@]}" "${setting}" "${command[@]}"
    [[ ${STATUS} != 0 ]] || fail 'Invalid explicit retention setting accepted'
  done
  run_capture "${TEST_ENV[@]}" BORG_KEEP_DAILY=3 "${command[@]}" --keep-weekly=2
  [[ ${STATUS} != 0 ]] || fail 'Explicit and manual retention mixed'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-daily=2 --keep-daily 3
  [[ ${STATUS} != 0 ]] || fail 'Duplicate retention rule accepted'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-last=2 --keep-secondly=3
  [[ ${STATUS} != 0 ]] || fail 'Duplicate retention alias accepted'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-daily=
  [[ ${STATUS} != 0 ]] || fail 'Empty manual retention accepted'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-daily ''
  [[ ${STATUS} != 0 ]] || fail 'Empty separate value accepted'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-daily
  [[ ${STATUS} != 0 ]] || fail 'Missing manual retention value accepted'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-weekly=bad
  [[ ${STATUS} != 0 ]] || fail 'Invalid manual retention value accepted'
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-da=2
  [[ ${STATUS} != 0 ]] || fail 'Abbreviated retention option accepted'
  [[ ! -e ${TEST_DIR}/calls/order ]] || fail 'Borg invoked with invalid retention'

  printf '\nBORG_OPTIONS_PRUNE=(--keep-daily=2)\nBORG_PATHS=(source)\n' >> "${CONFIG}"
  run_capture "${TEST_ENV[@]}" "${command[@]}" --keep-daily=3
  [[ ${STATUS} != 0 ]] || fail 'Duplicate rule from configuration and CLI accepted'
  run_capture "${TEST_ENV[@]}" BORG_KEEP_DAILY=3 "${WRAPPER}" -c "${CONFIG}" create+prune+check
  [[ ${STATUS} != 0 ]] || fail 'Cycle accepted conflicting retention'
  [[ ! -e ${TEST_DIR}/calls/order ]] || fail 'Invalid retention started a cycle'

  run_capture "${TEST_ENV[@]}" BORG_KEEP_DAILY= "${WRAPPER}" -c "${CONFIG}" list
  assert_status 0
  mock_args 1
  assert_equal "${ARGS[0]}" list
}

test_retention_preflight() {
  setup_mock
  local -a command=("${TEST_ENV[@]}" "${WRAPPER}" -c "${CONFIG}" prune)
  local value
  for value in 0d 00H; do
    run_capture "${TEST_ENV[@]}" BORG_KEEP_WITHIN="${value}" "${WRAPPER}" -c "${CONFIG}" prune
    assert_status 2
    run_capture "${command[@]}" --keep-within="${value}"
    assert_status 2
    run_capture "${command[@]}" --keep-within "${value}"
    assert_status 2
  done
  run_capture "${command[@]}" --keep-daily=0
  assert_status 2
  run_capture "${command[@]}" --keep-daily -0 --keep-weekly=00
  assert_status 2
  run_capture "${TEST_ENV[@]}" BORG_KEEP_HOURLY=0 BORG_KEEP_DAILY=0 BORG_KEEP_WEEKLY=0 \
    BORG_KEEP_MONTHLY=0 BORG_KEEP_YEARLY=0 "${WRAPPER}" -c "${CONFIG}" prune
  assert_status 2
  run_capture "${command[@]}" --prefix=A- --glob-archives=A-\*
  assert_status 2
  run_capture "${command[@]}" -P A- --prefix A-
  assert_status 2
  run_capture "${command[@]}" --glob-archives 'A-*' -a 'A-*'
  assert_status 2

  printf '%s\n' 'BORG_OPTIONS_PRUNE=(-P A-)' >> "${CONFIG}"
  run_capture "${command[@]}" -a 'A-*'
  assert_status 2
  run_capture "${command[@]}" --prefix=A-
  assert_status 2
  [[ ! -e ${TEST_DIR}/calls/order ]]
  run_capture "${command[@]}" --keep-daily=0 --keep-weekly=-1
  assert_status 0
  assert_retention 1 --keep-daily=0 --keep-weekly=-1
  run_capture "${command[@]}" --keep-within=0001H
  assert_status 0
  assert_retention 2 --keep-within=0001H
}
run_test test_retention_preflight

run_test test_retention_defaults
run_test test_retention_manual
run_test test_retention_aliases
run_test test_retention_invalid
