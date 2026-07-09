#!/system/bin/sh
set -eu

BASE=/data/backup_tools/smbd_runtime
SMBD=/data/backup_tools/smbd
CONF=$BASE/smb.conf
SHARE_PATH=${SMBD_SHARE_PATH:-/sdcard/SpeedBackup}
SHARE_NAME=${SMBD_SHARE_NAME:-SpeedBackup}
DEBUG_LEVEL=${SMBD_DEBUG_LEVEL:-10}

for dir in "$BASE" "$BASE/lock" "$BASE/state" "$BASE/cache" "$BASE/private" "$BASE/ncalrpc"; do
  mkdir -p "$dir"
  chmod 700 "$dir"
done

interfaces="127.0.0.1/8"
while IFS= read -r cidr; do
  [ -n "$cidr" ] || continue
  interfaces="$interfaces $cidr"
done <<EOF
$({ ip -o -4 addr show scope global 2>/dev/null || true; } | while read -r _ _ _ cidr _; do printf '%s\n' "$cidr"; done)
EOF

if [ "$interfaces" = "127.0.0.1/8" ]; then
  echo "No global IPv4 address found from: ip -o -4 addr show scope global" >&2
  echo "Connect Wi-Fi/mobile network or set up an interface before starting smbd." >&2
  exit 1
fi

cat >"$CONF" <<EOF
[global]
   server string = SpeedBackup Android SMB
   server role = standalone server
   workgroup = WORKGROUP

   security = user
   map to guest = Bad User
   guest account = root

   server min protocol = SMB2
   server max protocol = SMB3
   smb ports = 445

   load printers = no
   disable spoolss = yes
   printing = bsd
   printcap name = /dev/null

   lock directory = $BASE/lock
   state directory = $BASE/state
   cache directory = $BASE/cache
   private dir = $BASE/private
   pid directory = $BASE
   ncalrpc dir = $BASE/ncalrpc
   log file = $BASE/smbd.log
   max log size = 512

   interfaces = $interfaces
   bind interfaces only = yes

[$SHARE_NAME]
   path = $SHARE_PATH
   read only = no
   browseable = yes
   guest ok = yes
   guest only = yes
   force user = root
   create mask = 0664
   directory mask = 0775
EOF

chmod 600 "$CONF"
touch "$BASE/smbd.log"
chmod 600 "$BASE/smbd.log"

echo "Generated $CONF" >&2
echo "interfaces = $interfaces" >&2
echo "log file = $BASE/smbd.log" >&2

if [ "${SMBD_INTERACTIVE_DEBUG:-0}" = "1" ]; then
  echo "Starting diagnostic: $SMBD -i --debug-stdout -d $DEBUG_LEVEL -l $BASE -s $CONF" >&2
  exec "$SMBD" -i --debug-stdout -d "$DEBUG_LEVEL" -l "$BASE" -s "$CONF"
fi

echo "Starting: $SMBD -F --no-process-group -l $BASE -s $CONF" >&2

exec "$SMBD" -F --no-process-group -l "$BASE" -s "$CONF"
