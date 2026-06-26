#!/bin/bash
#
# setup.sh - stand up a named Cloudflare Tunnel for a Cloud PBX admin UI.
#
# Unlike a Quick Tunnel (random throwaway *.trycloudflare.com URL), a named
# tunnel gives a stable hostname on your own domain and lets you gate it
# behind Cloudflare Access (Zero Trust) policies.

set -euo pipefail

DOMAIN="${1:?Usage: setup.sh <your-domain.com> <tunnel-name>}"
TUNNEL_NAME="${2:?Usage: setup.sh <your-domain.com> <tunnel-name>}"

if ! command -v cloudflared &>/dev/null; then
    echo "Installing cloudflared..."
    mkdir -p --mode=0755 /usr/share/keyrings
    curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg -o /usr/share/keyrings/cloudflare-main.gpg
    echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main" \
        > /etc/apt/sources.list.d/cloudflared.list
    apt-get update -qq && apt-get install -y -qq cloudflared
fi

echo "Authenticating with Cloudflare (opens a browser)..."
cloudflared tunnel login

echo "Creating tunnel: $TUNNEL_NAME"
cloudflared tunnel create "$TUNNEL_NAME"

echo "Routing pbx-admin.$DOMAIN -> this tunnel"
cloudflared tunnel route dns "$TUNNEL_NAME" "pbx-admin.$DOMAIN"

echo "Installing as a persistent system service..."
cloudflared service install

echo
echo "Done. Edit config.yml with this tunnel's UUID/credentials path, then:"
echo "  sudo systemctl restart cloudflared"
echo
echo "Next: lock down pbx-admin.$DOMAIN with a Cloudflare Access policy"
echo "(see access_policy.json) so the admin UI requires authenticated"
echo "access even though it's now on a public hostname."
