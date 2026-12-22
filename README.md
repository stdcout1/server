# NixOS Server
## How to deploy
run 
```
nixos-anywhere --flake .#generic-nixos-facter --gen
erate-hardware-config nixos-facter facter.json root@<ip> -i /path/to/ssh/key
```
then deploy using deploy-rs
```
deploy .#server
```

## Orbeat public library

Before you push changes to Orbeat, run the manual test on Linux with KVM:

```sh
nix build --no-link .#checks.x86_64-linux.orbeat
```

The VM publishes a synthetic map through nginx, restarts Orbeat, and checks
the download and rate limit. It uses loopback and never contacts the live
library. After deployment, open **Library** at https://orbeat.nasirk.ca/.
An empty page is valid. A connection error is not.

Each library request opens one WebSocket. Listing, downloading, and publishing
share 12 requests per minute per IP, with a burst of 10 and at most four open
connections. Race traffic has a separate route. The game requires permission
to publish but does not verify ownership.

The server operator handles abuse and removal reports. Monitor free space
on `/var/lib/orbeat`. Allow 4 GiB for packages and indexes, plus SQLite
overhead, journals, and up to 160 MiB of temporary uploads.

For an approved removal, confirm the package digest. Stop `orbeat.service`
between races and back up `/var/lib/orbeat/library.sqlite3`. Remove the
matching package's `chunks` and `packages` rows in one SQLite transaction.
Check the database integrity before restarting the service. Verify the listing
afterward. Removal cannot recall copies that players already downloaded.
