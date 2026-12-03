# In-class demo script (about 5 minutes)

## Before class

- [ ] Connect to the NEU VPN and `ssh pextra`
- [ ] `cd ~/competitor-price-watch && docker compose --profile public ps`: all 6 containers *Up*
- [ ] `./scripts/tunnel-urls.sh`: note the 3 URLs. If the ntfy URL changed, update the phone subscription.
- [ ] `./scripts/set-price.sh 89.99 in && ./scripts/recheck.sh`: start from the original price
- [ ] Phone: ntfy app open, notifications on, volume up
- [ ] Browser tabs ready: dashboard (logged in), competitor page, this repo on GitHub
- [ ] Backup: screen recording of a full run, in case the network fails

## Script

### 1. Problem (30 s)

> Small online sellers compete on price with a few known rivals. Checking their pages by
> hand every day is slow and easy to miss, and price-intelligence SaaS costs tens to hundreds
> of dollars a month.

### 2. Users and goal (30 s)

> Target users: small and mid-sized online sellers. Goal: detect competitor price drops and
> restocks automatically and alert the seller on their phone within seconds.

### 3. Architecture (1 min)

Show the diagram in the README.

- Runs on our **Pextra private cloud VM** (Debian 13, Docker Compose), reached through the
  NEU VPN and an SSH bastion.
- **changedetection.io** checks pages every minute and reads the schema.org price data.
- **ntfy** pushes alerts to the phone.
- **Cloudflare tunnels** publish HTTPS URLs with outbound-only connections. No inbound port
  is open, and every service binds to `127.0.0.1`.
- Data lives in a Docker **volume**, so it survives container rebuilds.

### 4. Live demo (2 min)

1. **Competitor page** tab: "This is a competitor's product page: earbuds at **$89.99**."
2. **Dashboard** tab: show the watch, its last check, and the price history.
3. In the terminal:
   ```bash
   ./scripts/set-price.sh 67.00
   ./scripts/recheck.sh
   ```
4. **Hold up the phone** when the alert arrives:
   *Competitor price change: 89.99 → 67.0*.
5. Refresh the competitor page ($67.00). In the dashboard, open the watch's **history / diff**.
6. Optional: `./scripts/set-price.sh 67.00 out && ./scripts/recheck.sh` shows an out-of-stock alert.

### 5. Reliability and security (30 s)

```bash
docker compose restart changedetection
```

Refresh the dashboard: the watch and its full history are still there (volume persistence).
Then mention the security design: password before going public (SSRF), loopback-only ports,
secret topic in `.env`, and pinned image versions.

### 6. Repository (30 s)

Show the GitHub repo: README with reproduction steps, `docker-compose.yml`, scripts, and the
MIT license.

## After the demo

```bash
./scripts/set-price.sh 89.99 in && ./scripts/recheck.sh
```

## If something goes wrong

| Problem | Quick fix |
|---|---|
| Tunnel URL doesn't open | `docker compose --profile public restart tunnel-app` then `./scripts/tunnel-urls.sh` |
| No phone alert | Show the alert in the ntfy web page instead: open the ntfy URL + `/<topic>` in the browser |
| Network down | Play the backup recording |
