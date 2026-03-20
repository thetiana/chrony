# Chrony Docker image

This image builds `/etc/chrony/chrony.conf` at container startup from environment variables.

## Runtime requirements

Required container capabilities:

- `SYS_TIME`
- `SYS_NICE`

Optional device mounts:

- `/dev/pps0`
- `/dev/pps1`
- `/dev/ptp0`
- `/dev/shm`

## Fallback behavior

If no supported environment variables are set, the container copies `/etc/chrony/chrony.template.conf` to `/etc/chrony/chrony.conf`.
At startup, the container prints the rendered `/etc/chrony/chrony.conf` to stdout so it is visible in container logs.

## Generic env mapping

The recommended interface is:

- `CHRONY_<DIRECTIVE>=<arguments>` for single-use directives.
- `CHRONY_<DIRECTIVE>_<N>=<arguments>` for directives that can appear multiple times.

The directive name is converted to lowercase and written as a chrony configuration line. This supports official directives from `chrony.conf(5)`, for example:

- `CHRONY_SERVER_1="0.pool.ntp.org iburst"` -> `server 0.pool.ntp.org iburst`
- `CHRONY_POOL_1="pool.ntp.org iburst maxsources 4"` -> `pool pool.ntp.org iburst maxsources 4`
- `CHRONY_PEER_1="time.example.com iburst"` -> `peer time.example.com iburst`
- `CHRONY_REFCLOCK_1="PHC /dev/ptp0 refid PTP poll 0 dpoll -2 offset 0"` -> `refclock PHC /dev/ptp0 refid PTP poll 0 dpoll -2 offset 0`
- `CHRONY_ALLOW_1="192.168.0.0/16"` -> `allow 192.168.0.0/16`
- `CHRONY_DENY_1="all"` -> `deny all`
- `CHRONY_BINDADDRESS="0.0.0.0"` -> `bindaddress 0.0.0.0`
- `CHRONY_BINDCMDADDRESS="0.0.0.0"` -> `bindcmdaddress 0.0.0.0`
- `CHRONY_LOCAL="stratum 10"` -> `local stratum 10`
- `CHRONY_RTCFILE="/var/lib/chrony/rtc"` -> `rtcfile /var/lib/chrony/rtc`
- `CHRONY_NTSDUMPDIR="/var/lib/chrony/nts"` -> `ntsdumpdir /var/lib/chrony/nts`
- `CHRONY_LOGDIR="/var/log/chrony"` -> `logdir /var/log/chrony`
- `CHRONY_LOG="measurements statistics tracking"` -> `log measurements statistics tracking`
- `CHRONY_RTCSYNC=""` -> `rtcsync`

The container always writes a `driftfile` line. Set it with `CHRONY_DRIFTFILE` or legacy `DRIFTFILE`. If neither is set, `/var/lib/chrony/drift` is used.

## Legacy compatibility envs

The container also keeps these compatibility variables:

- `DRIFTFILE`
- `MAKESTEP`
- `ALLOW_CIDR`
- `BIND_ADDRESS`
- `LOCAL_STRATUM`
- `NTP_SERVER_<N>`
- `GPS_ENABLE`, `GPS<N>_ENABLE`, `GPS<N>_DEVICE`, `GPS<N>_REFID`, `GPS<N>_OFFSET`, `GPS<N>_DELAY`
- `PPS<N>_ENABLE`, `PPS<N>_DEVICE`, `PPS<N>_REFID`, `PPS<N>_PREFER`

Use `CHRONY_REFCLOCK_<N>` for PHC/PTP and any other official refclock type.

## Example

```yaml
services:
  chrony:
    build:
      context: .
    environment:
      CHRONY_DRIFTFILE: /var/lib/chrony/drift
      CHRONY_MAKESTEP: 1 3
      CHRONY_ALLOW_1: 0.0.0.0/0
      CHRONY_BINDADDRESS: 0.0.0.0
      CHRONY_SERVER_1: 0.pool.ntp.org iburst
      CHRONY_SERVER_2: 1.pool.ntp.org iburst
      CHRONY_REFCLOCK_1: SHM 0 refid GPS offset 0.5 delay 0.2
      CHRONY_REFCLOCK_2: PPS /dev/pps0 refid PPS prefer
      CHRONY_REFCLOCK_3: PHC /dev/ptp0 refid PTP poll 0 dpoll -2 offset 0
      CHRONY_LOCAL: stratum 10
    cap_add:
      - SYS_TIME
      - SYS_NICE
    devices:
      - /dev/pps0:/dev/pps0
      - /dev/ptp0:/dev/ptp0
    volumes:
      - /dev/shm:/dev/shm
      - chrony-data:/var/lib/chrony
```
