# tunnel-registry

Named SSH tunnels that start and stop from one JSON registry. It fits jump hosts, DNS lab environments, and short-lived debugging sessions without a daemon.

## Quick start

```sh
git clone https://github.com/ladimirkrivcov/tunnel-registry.git
cd tunnel-registry
bin/tunnel list
```

```text
dns-primary   bastion.dns.internal  15353 -> ns1.dns.internal:53
dns-secondary bastion.dns.internal  15354 -> ns2.dns.internal:53
resolver      bastion.dns.internal  15355 -> resolver.dns.internal:53
```

Start and inspect a tunnel:

```sh
bin/tunnel start dns-primary
bin/tunnel status dns-primary
```

```text
started: dns-primary
running: dns-primary
```

Stop it with `bin/tunnel stop dns-primary`.

## How it works

The command reads `conf/tunnels.json` and opens each SSH connection with a named control socket:

- `ssh -M -S <socket>` starts the tunnel in the background.
- `ssh -S <socket> -O exit` closes it without guessing process IDs.
- Sockets live under `${XDG_RUNTIME_DIR:-/tmp}/tunnel-manager`.

There is no supervisor process. The OpenSSH client owns each connection.

## Registry format

The registry is a JSON object with a `tunnels` map. Every entry needs `host`, `user`, `port`, `local_port`, `remote_host`, and `remote_port`.

```json
{
  "tunnels": {
    "dns-primary": {
      "host": "bastion.dns.internal",
      "user": "deploy",
      "port": 22,
      "local_port": 15353,
      "remote_host": "ns1.dns.internal",
      "remote_port": 53
    }
  }
}
```

Point the CLI at another file with `TUNNEL_REGISTRY=/path/to/registry.json`.

## Commands

| Command | Behavior |
| --- | --- |
| `tunnel list` | Print registered tunnels and their forward targets. |
| `tunnel start <name>` | Open the named tunnel in the background. |
| `tunnel stop <name>` | Close the named tunnel through its control socket. |
| `tunnel status <name>` | Report whether the control socket exists. |

Exit codes: `0` success, `1` registry or SSH failure, `2` usage error.

## Development and tests

```sh
shellcheck -S error bin/tunnel lib/*.sh tests/*.sh
tests/run.sh
```

Use `TUNNEL_DRY_RUN=1` to print the SSH command without connecting:

```sh
TUNNEL_DRY_RUN=1 bin/tunnel start resolver
```

The tests use a temporary registry and do not touch the network.

## Limitations

The manager expects an OpenSSH client and `python3` for JSON parsing. It does not reconnect dropped tunnels, rotate credentials, or store secrets; authentication comes from your SSH agent and `~/.ssh/config`.
