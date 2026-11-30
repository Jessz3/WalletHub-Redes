#!/bin/sh
set -eu

if [ ! -s /run/secrets/authorized_keys ]; then
  echo "No se encontró ninguna llave pública en /run/secrets/authorized_keys" >&2
  exit 1
fi

cp /run/secrets/authorized_keys /home/wallethub/.ssh/authorized_keys
chown wallethub:wallethub /home/wallethub/.ssh/authorized_keys
chmod 600 /home/wallethub/.ssh/authorized_keys

if [ ! -f /etc/ssh/host_keys/ssh_host_ed25519_key ]; then
  ssh-keygen -q -t ed25519 -N "" -f /etc/ssh/host_keys/ssh_host_ed25519_key
fi

exec /usr/sbin/sshd -D -e -h /etc/ssh/host_keys/ssh_host_ed25519_key
