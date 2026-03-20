#!/usr/bin/env bash
set -eu

TEMPLATE_CONFIG="/etc/chrony/chrony.template.conf"
FINAL_CONFIG="/etc/chrony/chrony.conf"
DEFAULT_DRIFTFILE="/var/lib/chrony/drift"

append_line() {
  if [ -n "${1:-}" ]; then
    printf '%s\n' "$1" >> "$FINAL_CONFIG"
  fi
}

is_true() {
  [ "${1:-false}" = "true" ]
}

list_env_names() {
  compgen -e | sort -V
}

list_indexes() {
  prefix="$1"
  list_env_names | grep -oE "^${prefix}[0-9]+_" | sed -E "s/^${prefix}([0-9]+)_$/\1/" | sort -uV || true
}

has_legacy_env() {
  list_env_names | grep -qE '^(NTP_SERVER_[0-9]+|GPS(_ENABLE|[0-9]+_[A-Z0-9_]+)|PPS[0-9]+_[A-Z0-9_]+|LOCAL_STRATUM|ALLOW_CIDR|BIND_ADDRESS|MAKESTEP|DRIFTFILE)$'
}

has_generic_env() {
  list_env_names | grep -q '^CHRONY_'
}

generate_legacy_ntp_servers() {
  list_env_names | grep '^NTP_SERVER_' | sort -V | while read -r key; do
    value="${!key}"
    if [ -n "$value" ]; then
      append_line "server $value"
    fi
  done || true
}

generate_legacy_gps() {
  global_enable="${GPS_ENABLE:-false}"
  indexes="$(list_indexes GPS)"

  if [ -z "$indexes" ]; then
    return
  fi

  for index in $indexes; do
    eval "enabled=\${GPS${index}_ENABLE:-$global_enable}"
    if ! is_true "$enabled"; then
      continue
    fi

    eval "device=\${GPS${index}_DEVICE:-}"
    eval "refid=\${GPS${index}_REFID:-}"
    eval "offset=\${GPS${index}_OFFSET:-}"
    eval "delay=\${GPS${index}_DELAY:-}"

    if [ -z "$device" ] || [ -z "$refid" ]; then
      continue
    fi

    line="refclock ${device} refid ${refid}"

    if [ -n "$offset" ]; then
      line="$line offset ${offset}"
    fi

    if [ -n "$delay" ]; then
      line="$line delay ${delay}"
    fi

    append_line "$line"
  done
}

generate_legacy_pps() {
  indexes="$(list_indexes PPS)"

  if [ -z "$indexes" ]; then
    return
  fi

  for index in $indexes; do
    eval "enabled=\${PPS${index}_ENABLE:-false}"
    if ! is_true "$enabled"; then
      continue
    fi

    eval "device=\${PPS${index}_DEVICE:-}"
    eval "refid=\${PPS${index}_REFID:-}"
    eval "prefer=\${PPS${index}_PREFER:-false}"

    if [ -z "$device" ] || [ -z "$refid" ]; then
      continue
    fi

    line="refclock PPS ${device} refid ${refid}"
    if is_true "$prefer"; then
      line="$line prefer"
    fi
    append_line "$line"
  done
}

generate_generic_directives() {
  list_env_names | grep '^CHRONY_' | sort -V | while read -r key; do
    case "$key" in
      CHRONY_DRIFTFILE)
        continue
        ;;
    esac

    value="${!key}"
    name="${key#CHRONY_}"
    directive="$name"

    if printf '%s' "$name" | grep -qE '^[A-Z0-9]+_[0-9]+$'; then
      directive="${name%_*}"
    fi

    directive=$(printf '%s' "$directive" | tr 'A-Z' 'a-z')

    if [ -n "$value" ]; then
      append_line "$directive $value"
    else
      append_line "$directive"
    fi
  done || true
}

log_rendered_config() {
  printf '%s\n' '----- BEGIN /etc/chrony/chrony.conf -----'
  cat "$FINAL_CONFIG"
  printf '%s\n' '----- END /etc/chrony/chrony.conf -----'
}

mkdir -p /var/lib/chrony

if has_generic_env || has_legacy_env; then
  : > "$FINAL_CONFIG"
  append_line "driftfile ${CHRONY_DRIFTFILE:-${DRIFTFILE:-$DEFAULT_DRIFTFILE}}"

  if [ -n "${MAKESTEP:-}" ]; then
    append_line "makestep ${MAKESTEP}"
  fi

  if [ -n "${ALLOW_CIDR:-}" ]; then
    append_line "allow ${ALLOW_CIDR}"
  fi

  if [ -n "${BIND_ADDRESS:-}" ]; then
    append_line "bindaddress ${BIND_ADDRESS}"
  fi

  generate_legacy_ntp_servers
  generate_legacy_gps
  generate_legacy_pps

  if [ -n "${LOCAL_STRATUM:-}" ]; then
    append_line "local stratum ${LOCAL_STRATUM}"
  fi

  generate_generic_directives
else
  cp "$TEMPLATE_CONFIG" "$FINAL_CONFIG"
fi

log_rendered_config
exec chronyd -d -f "$FINAL_CONFIG"
