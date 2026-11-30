#!/bin/sh
# Renders the config from environment variables (Asterisk does not expand ${...}
# in .conf files), then starts Asterisk.
set -eu

# Fail closed without restart-looping and without taking the Dograh stack down.
for v in ASTERISK_ARI_PASSWORD ASTERISK_SOFTPHONE_PASSWORD ASTERISK_EXTERNAL_IP; do
  eval "val=\${$v:-}"
  if [ -z "$val" ]; then
    echo "asterisk: $v is not set - not starting. Set it and redeploy." >&2
    exec sleep infinity
  fi
done

# Dograh generates this name after the ARI configuration is saved.
STASIS_APP="${ASTERISK_STASIS_APP:-dograh_unset}"

ETC=/etc/asterisk
umask 077
mkdir -p "$ETC" /var/run/asterisk /var/log/asterisk /var/lib/asterisk /var/spool/asterisk

cat > "$ETC/asterisk.conf" <<EOF
[options]
verbose = 3
EOF

cat > "$ETC/modules.conf" <<EOF
[modules]
autoload = yes
noload = chan_sip.so
EOF

cat > "$ETC/logger.conf" <<EOF
[logfiles]
console = notice,warning,error,verbose
EOF

cat > "$ETC/http.conf" <<EOF
[general]
enabled = yes
bindaddr = 0.0.0.0
bindport = 8088
EOF

cat > "$ETC/ari.conf" <<EOF
[general]
enabled = yes

[dograh]
type = user
read_only = no
password = ${ASTERISK_ARI_PASSWORD}
EOF

cat > "$ETC/websocket_client.conf" <<EOF
[dograh]
type = websocket_client
uri = ws://api:8000/api/v1/telephony/ws/ari
protocols = media
EOF

cat > "$ETC/rtp.conf" <<EOF
[general]
rtpstart = 20000
rtpend = 20019
EOF

cat > "$ETC/pjsip.conf" <<EOF
[transport-udp]
type = transport
protocol = udp
bind = 0.0.0.0:5070
external_media_address = ${ASTERISK_EXTERNAL_IP}
external_signaling_address = ${ASTERISK_EXTERNAL_IP}
local_net = 172.16.0.0/12

[softphone]
type = endpoint
context = from-internal
disallow = all
allow = ulaw,alaw
auth = softphone
aors = softphone
direct_media = no
rtp_symmetric = yes
force_rport = yes
rewrite_contact = yes

[softphone]
type = auth
auth_type = userpass
username = softphone
password = ${ASTERISK_SOFTPHONE_PASSWORD}

[softphone]
type = aor
max_contacts = 1
EOF

# Only extension 8000 is routed: no trunk, so nothing can dial out.
cat > "$ETC/extensions.conf" <<EOF
[from-internal]
exten => 8000,1,NoOp(Dograh agent)
 same => n,Stasis(${STASIS_APP})
 same => n,Hangup()
EOF

exec /usr/sbin/asterisk -f
