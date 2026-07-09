# Android Samba arm64 artifacts

These files were built from Samba 4.24.4 for Android `arm64-v8a` / API 23.

## Files

- `smbclient-arm64-v8a-static`
- `smbd-arm64-v8a-static`

## Verification

Both binaries are AArch64 static-pie executables with no dynamic library dependencies and no ELF interpreter.

Expected checks:

```sh
readelf -l smbclient-arm64-v8a-static | grep -A2 TLS
readelf -l smbd-arm64-v8a-static | grep -A2 TLS
```

The TLS program header alignment must be `0x40` on Android ARM64. A stale artifact with `0x8` will fail on Bionic with:

```text
executable's TLS segment is underaligned: alignment is 8, needs to be at least 64 for ARM64 Bionic
```

Current hashes:

```text
a5141ce5e0051f5a94d1c9f89bfddb0dc394364dda2c43ddd0f1492e073b6e7a  smbclient-arm64-v8a-static
471d3bf699dbf9d12be908e7d182d83bbe3753380a76716c2760ed6d9abf15e1  smbd-arm64-v8a-static
```

## Size optimization candidates

The canonical artifacts above are still the unstripped, device-verified files. Local unstripped backups were kept under `debug-originals/` before any candidate promotion, but those backups are not published in this repository:

```text
debug-originals/smbclient-arm64-v8a-static.unstripped
debug-originals/smbd-arm64-v8a-static.unstripped
debug-originals/SHA256SUMS.original
```

Local strip candidates were generated under `candidates/`, but they are not published in this repository because Android device smoke validation has not completed. The most compact candidates were produced with Android NDK `llvm-strip --strip-all`:

```text
1866c6199998dbccfa7e7a3727e51f274cafaa8cd18752d345c62e38f28031e8  candidates/smbclient-arm64-v8a-static.strip-all
f9be4ce24641f6cbf99226524698726a0da75276ef1ac275b57b5fe2ea34dc23  candidates/smbd-arm64-v8a-static.strip-all
```

Approximate local sizes:

```text
smbclient-arm64-v8a-static: 17M -> 9.9M
smbd-arm64-v8a-static:      21M -> 14M
```

Local ELF checks passed for both `strip-all` candidates: AArch64 static-pie shape is preserved, no `INTERP` program header was found, and the TLS program header alignment remains `0x40`.

Do not promote these candidates over the canonical artifact names until an Android device smoke test passes. The interrupted validation command had not completed after adb was disconnected, so the required device checks are still pending:

```sh
/data/local/tmp/samba-strip-test/smbclient -V
/data/local/tmp/samba-strip-test/smbd -V
/data/local/tmp/samba-strip-test/smbd -b
```

## Android passwd NULL fields

Android Bionic can return `NULL` for optional `struct passwd` string fields including `pw_passwd` and `pw_gecos`. The bundled `smbd` preserves those NULL optional fields when copying passwd records, and `samu_set_unix()` now treats a NULL `pw_gecos` as having zero commas before delegating fullname storage to the existing passdb setter.

The `smbd` artifact above was rebuilt after both Android-specific startup crashes were fixed and verified on device:

- `/data/local/tmp/smbd-debug -D -s /data/local/tmp/smbd-root.conf -d 10` reached `daemon_ready`, bound `127.0.0.1:1445`, and logged `waiting for connections`.
- `SMBD_INTERACTIVE_DEBUG=1 SMBD_DEBUG_LEVEL=10 /data/backup_tools/run-smbd-android.sh` kept `/data/backup_tools/smbd` alive, bound port `445` on loopback and device interfaces, and logged `waiting for connections`.
- `/data/backup_tools/smbd` hash on device matched `471d3bf699dbf9d12be908e7d182d83bbe3753380a76716c2760ed6d9abf15e1`.

The Android cross-build tree used here does not expose the `pdbtest` selftest target, so the final acceptance signal for this artifact is the root-owned Android runtime repro plus the `/data/backup_tools` wrapper diagnostic.

## Phone deploy smoke test

```sh
adb push smbclient-arm64-v8a-static /sdcard/smbclient
adb shell su -c 'cp /sdcard/smbclient /data/backup_tools/smbclient && chmod 755 /data/backup_tools/smbclient'
adb shell su -c 'readelf -l /data/backup_tools/smbclient | grep -A2 TLS'
adb shell su -c '/data/backup_tools/smbclient -V'
```

For `smbd`, do not start it as a persistent service until the runtime config under `/data/backup_tools/smbd_runtime/` includes an explicit `interfaces` line.

## smbd Android config

Use `run-smbd-android.sh` to start `smbd`. It creates the runtime directories, generates `/data/backup_tools/smbd_runtime/smb.conf`, discovers global IPv4 CIDRs with `ip -o -4 addr show scope global`, and starts `smbd` with both an explicit log basename and explicit config path:

```sh
/data/backup_tools/smbd -F --no-process-group -l /data/backup_tools/smbd_runtime -s /data/backup_tools/smbd_runtime/smb.conf
```

For startup debugging, run the wrapper in interactive mode instead. Samba's `-F` foreground option still enters daemon startup mode when Android shell stdin is not a socket, which can leave only a stale pid file if the daemon exits early. Interactive mode keeps the fatal startup error on stdout:

```sh
SMBD_INTERACTIVE_DEBUG=1 SMBD_DEBUG_LEVEL=10 /data/backup_tools/run-smbd-android.sh
```

This diagnostic mode executes:

```sh
/data/backup_tools/smbd -i --debug-stdout -d 10 -l /data/backup_tools/smbd_runtime -s /data/backup_tools/smbd_runtime/smb.conf
```

Use diagnostic mode to capture the real startup failure. Use the default wrapper mode for the long-running daemon once startup is clean.

To debug the current `smbd.pid` exists but no `:445` listener symptom, run:

```sh
adb push smbd-arm64-v8a-static /sdcard/smbd
adb push run-smbd-android.sh /sdcard/run-smbd-android.sh
adb shell su -c 'cp /sdcard/smbd /data/backup_tools/smbd && chmod 755 /data/backup_tools/smbd'
adb shell su -c 'cp /sdcard/run-smbd-android.sh /data/backup_tools/run-smbd-android.sh && chmod 755 /data/backup_tools/run-smbd-android.sh'
adb shell su -c 'mkdir -p /data/backup_tools/smbd_runtime'
adb shell su -c 'rm -f /data/backup_tools/smbd_runtime/smbd.pid /data/backup_tools/smbd_runtime/smbd.stdout'
adb shell su -c 'SMBD_INTERACTIVE_DEBUG=1 SMBD_DEBUG_LEVEL=10 /data/backup_tools/run-smbd-android.sh >/data/backup_tools/smbd_runtime/smbd.stdout 2>&1 &'
adb shell su -c 'sleep 2; pidof smbd || true; ss -ltnp 2>/dev/null | grep :445 || netstat -ltnp 2>/dev/null | grep :445 || true'
adb shell su -c 'ls -la /data/backup_tools/smbd_runtime /data/backup_tools/smbd_runtime/lock /data/backup_tools/smbd_runtime/lock/msg.lock /data/backup_tools/smbd_runtime/private/msg.sock 2>/dev/null || true'
adb shell su -c 'tail -200 /data/backup_tools/smbd_runtime/smbd.stdout; tail -200 /data/backup_tools/smbd_runtime/smbd.log 2>/dev/null || true'
```

If `smbd.stdout` contains only `messaging_dgm_get_unique failed: No such file or directory`, keep looking further down the same output for the real exit reason. That message can come from a child process lookup before the child has created `lock/msg.lock/<pid>` and is not necessarily the fatal error by itself.

Deploy with:

```sh
adb push smbd-arm64-v8a-static /sdcard/smbd
adb push run-smbd-android.sh /sdcard/run-smbd-android.sh
adb shell su -c 'cp /sdcard/smbd /data/backup_tools/smbd && chmod 755 /data/backup_tools/smbd'
adb shell su -c 'cp /sdcard/run-smbd-android.sh /data/backup_tools/run-smbd-android.sh && chmod 755 /data/backup_tools/run-smbd-android.sh'
adb shell su -c '/data/backup_tools/run-smbd-android.sh'
```

The generated `[global]` section includes:

```text
log file = /data/backup_tools/smbd_runtime/smbd.log
pid directory = /data/backup_tools/smbd_runtime
lock directory = /data/backup_tools/smbd_runtime/lock
state directory = /data/backup_tools/smbd_runtime/state
cache directory = /data/backup_tools/smbd_runtime/cache
private dir = /data/backup_tools/smbd_runtime/private
ncalrpc dir = /data/backup_tools/smbd_runtime/ncalrpc
interfaces = 127.0.0.1/8 <phone-ip-cidr>
bind interfaces only = yes
```

The uploaded device `smb.conf` already had the runtime directories and `log file` configured, but it was missing `interfaces` and `bind interfaces only`. That is the P0 startup blocker.

If `smbd` tries to log under `/tmp/samba-android-arm64-static/samba-install/var/`, it is using the binary's compiled-in log basename before or instead of the runtime config. Start with `-l /data/backup_tools/smbd_runtime` to avoid that fallback, and rebuild later with `--with-logfilebase=/data/backup_tools/smbd_runtime` if you want the binary default fixed too.
