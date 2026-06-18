#!/usr/bin/env bash
# shellcheck shell=bash

registry_path() {
  local registry="${1:-${TUNNEL_REGISTRY:-conf/tunnels.json}}"
  printf '%s\n' "$registry"
}

validate_registry() {
  local registry=$1
  if [[ ! -f "$registry" ]]; then
    printf 'registry not found: %s\n' "$registry" >&2
    return 1
  fi

  python3 - "$registry" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, encoding='utf-8') as fh:
    data = json.load(fh)

if not isinstance(data, dict) or not isinstance(data.get('tunnels'), dict):
    raise SystemExit('registry must contain a tunnels object')

required = {'host', 'user', 'port', 'local_port', 'remote_host', 'remote_port'}
for name, entry in data['tunnels'].items():
    if not isinstance(name, str) or not name:
        raise SystemExit('tunnel names must be non-empty strings')
    if not isinstance(entry, dict):
        raise SystemExit(f'tunnel {name} must be an object')
    missing = required - entry.keys()
    if missing:
        joined = ', '.join(sorted(missing))
        raise SystemExit(f'tunnel {name} missing: {joined}')
    for key in ('port', 'local_port', 'remote_port'):
        value = entry[key]
        if not isinstance(value, int) or isinstance(value, bool) or not 1 <= value <= 65535:
            raise SystemExit(f'tunnel {name} has invalid {key}')
PY
}

list_tunnel_names() {
  local registry=$1
  python3 - "$registry" <<'PY'
import json
import sys

with open(sys.argv[1], encoding='utf-8') as fh:
    data = json.load(fh)

for name in sorted(data['tunnels']):
    print(name)
PY
}

tunnel_field() {
  local registry=$1 name=$2 field=$3
  python3 - "$registry" "$name" "$field" <<'PY'
import json
import sys

registry, name, field = sys.argv[1:4]
with open(registry, encoding='utf-8') as fh:
    data = json.load(fh)

entry = data['tunnels'].get(name)
if entry is None:
    raise SystemExit(f'unknown tunnel: {name}')
value = entry.get(field)
if value is None:
    raise SystemExit(f'tunnel {name} missing field: {field}')
print(value)
PY
}
