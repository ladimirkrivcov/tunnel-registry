#!/usr/bin/env bash
# shellcheck shell=bash

runtime_dir() {
  printf '%s\n' "${XDG_RUNTIME_DIR:-/tmp}/tunnel-manager"
}

control_socket() {
  local name=$1
  printf '%s/%s.sock\n' "$(runtime_dir)" "$name"
}

ensure_runtime_dir() {
  mkdir -p "$(runtime_dir)"
}

print_tunnels() {
  local registry=$1
  local name host local_port remote_host remote_port

  while IFS= read -r name; do
    host=$(tunnel_field "$registry" "$name" host)
    local_port=$(tunnel_field "$registry" "$name" local_port)
    remote_host=$(tunnel_field "$registry" "$name" remote_host)
    remote_port=$(tunnel_field "$registry" "$name" remote_port)
    printf '%-12s %-22s %5s -> %s:%s\n' "$name" "$host" "$local_port" "$remote_host" "$remote_port"
  done < <(list_tunnel_names "$registry")
}

start_tunnel() {
  local registry=$1 name=$2
  validate_registry "$registry"

  local host user port local_port remote_host remote_port socket
  host=$(tunnel_field "$registry" "$name" host)
  user=$(tunnel_field "$registry" "$name" user)
  port=$(tunnel_field "$registry" "$name" port)
  local_port=$(tunnel_field "$registry" "$name" local_port)
  remote_host=$(tunnel_field "$registry" "$name" remote_host)
  remote_port=$(tunnel_field "$registry" "$name" remote_port)
  socket=$(control_socket "$name")

  ensure_runtime_dir
  if [[ -S "$socket" ]]; then
    printf 'already running: %s\n' "$name"
    return 0
  fi

  local ssh_args=(-M -S "$socket" -f -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -p "$port" -L "${local_port}:${remote_host}:${remote_port}" "$user@$host")
  if [[ ${TUNNEL_DRY_RUN:-0} == "1" ]]; then
    printf 'ssh'
    printf ' %q' "${ssh_args[@]}"
    printf '\n'
    return 0
  fi

  ssh "${ssh_args[@]}"
  printf 'started: %s\n' "$name"
}

stop_tunnel() {
  local registry=$1 name=$2
  validate_registry "$registry"

  local host user socket
  host=$(tunnel_field "$registry" "$name" host)
  user=$(tunnel_field "$registry" "$name" user)
  socket=$(control_socket "$name")

  if [[ ! -S "$socket" ]]; then
    printf 'not running: %s\n' "$name"
    return 0
  fi

  if [[ ${TUNNEL_DRY_RUN:-0} == "1" ]]; then
    printf 'ssh -S %q -O exit %s@%s\n' "$socket" "$user" "$host"
    return 0
  fi

  ssh -S "$socket" -O exit "$user@$host" >/dev/null 2>&1 || true
  printf 'stopped: %s\n' "$name"
}

status_tunnel() {
  local registry=$1 name=$2
  validate_registry "$registry"
  tunnel_field "$registry" "$name" host >/dev/null

  local socket
  socket=$(control_socket "$name")
  if [[ -S "$socket" ]]; then
    printf 'running: %s\n' "$name"
  else
    printf 'stopped: %s\n' "$name"
  fi
}
