# Plan: nixos becomes the home router

!!! warning "Plan only"
    Nothing here is built or deployed. No code, inventory or value changes
    come with this page. Written 2026-12-31. What the machine runs today:
    [nixos](nixos.md).

**Goal:** turn `nixos` from a gaming desktop into a headless machine that
runs 24/7 as the home's router, firewall, DNS server and small service
host. An SFP+ fiber stick takes the place of the provider's gateway.

**Why this machine:** it is already due to become a server, its CPU has
built-in graphics (so no graphics card is needed), and it has a full-size
slot for the network card.

## The network

```mermaid
flowchart LR
    F(["Provider fiber"]) --> S["SFP+ fiber stick"]
    subgraph R ["nixos, the router"]
        W["port 1: WAN"] --> FW["firewall, NAT"]
        FW --> B["ports 2 to 4: one LAN bridge"]
    end
    S --> W
    B -->|"10G copper cable"| SW["2.5G switch"]
    SW --> AP["Wi-Fi access point"]
    SW --> PC["wired machines"]
```

The onboard gigabit port is the WAN during the trial run (phase 4). After
that it is a spare.

## Hardware

| Part | State | What to do |
| --- | --- | --- |
| MSI Z270 board, i7-7700K | have | keep |
| RAM, 4x 8 GB DDR4 | have | keep the two sticks that report the same G.Skill part number (16 GB); the rest can go to a gaming PC |
| Quad-port 10G SFP+ card (Intel X710) | have | top x16 slot |
| XGS-PON SFP+ stick | have | needs a fan aimed at it: these run hot |
| Graphics card | have | take it out |
| 850 W 80 Plus Silver power supply | have | **replace**: most Silver units date from about 2009 to 2012, so it is probably out of warranty. Check the label. Any good 550 W to 750 W unit with a 10-year warranty fits |
| UPS | to buy | worth more than a second drive: a power cut takes the whole house offline |
| Second SSD for a mirror | to decide | see [Disks](#disks) |
| 2.5G switch with one SFP+ port, SFP+ copper cable, access point | chosen | the cable is 0.5 m, so the switch sits beside the router. The switch listing does not mention PoE: use the access point's own power adapter or a PoE+ injector |

### BIOS

| Setting | Value | Why |
| --- | --- | --- |
| XMP | off | the hardware scan reports 3200 MT/s, so it looks on today. Routing gains nothing from it and stock speed is more stable |
| CPU overclock | off | stability and power |
| CPU C-states | on | lower idle power |
| After a power cut | power on | nobody has to press the button |
| Boot display | built-in graphics | the graphics card is gone |

Run a memory test for one night after these changes.

### Disks

Mirror two drives with software RAID1, the boot partition included, as on
[euc-hel-0](euc-hel-0.md) (`machines/euc-hel-0/disko.nix`). Not the
board's own RAID.

- The board has three M.2 slots. Some may share lanes with SATA ports:
  check the manual before choosing slots.
- Cheapest option: pair the NVMe drive with the 500 GB SATA SSD that holds
  the Steam library today, if its SMART data is healthy. The mirror is then
  about 500 GB, plenty for a router.
- A mirror keeps the house online when a drive dies. It is **not** a
  backup.

!!! danger "This wipes the machine"
    `disko.nix` is install-time truth. The new layout means a reinstall.
    Both users' home folders, the Steam library and the shared hard drive
    must be copied off first.

## Software

Most of this already exists in external-systems/clanServices. Home uses
`ingress` today; `router` and `netif` would be new here.

| Job | What does it | State |
| --- | --- | --- |
| Links, WAN lease, IPv6 prefix | `netif` | proven in VM tests, new to this fleet |
| Firewall, NAT, DHCP, IPv6 announcements | `router` | proven in VM tests, new to this fleet |
| Home DNS, optional blocklist, local names | CoreDNS, part of `router` | same |
| HTTPS for home services | Traefik, through `ingress` | runs on euc-hel-0 |
| Banning attackers | CrowdSec, through `ingress` | runs on euc-hel-0; does little until something is open to the internet |
| Wi-Fi management | Omada controller in a container | new. About 2 GB of RAM; version 6 needs a CPU with AVX, which this one has |
| Remote access | the tailnet | exists |

Rules for this machine:

- **Keep it small.** No builds, no Kubernetes, no gaming, no desktop. A
  crash here takes the house offline.
- **Native services first**, containers only when there is no module.
- **A container's port goes on loopback**, behind Traefik. A published port
  can go around the firewall. Omada is the exception: it needs host
  networking to find the access point, so pin its version, limit its
  memory and give it 60 seconds to stop (its database breaks on a hard
  stop).
- **Nothing is open to the internet** until the router has been stable for
  a few weeks.
- **DNS must work without the tailnet or euc-hel-0.**

Start with **one LAN zone**. Separate zones for smart-home devices and
guests come later: they need VLANs on the switch, and casting between zones
does not work yet (see [Known gaps](#known-gaps)).

## What changes, by repo

In merge order. Each line is its own PR.

| Repo | Change |
| --- | --- |
| not-secrets | placeholder values for a router: the WAN link, the LAN link, the NICs' addresses, the LAN network |
| secrets | the real values, and the WAN hardware address the provider expects |
| clanServices | only if a [known gap](#known-gaps) has to be closed first |
| home: `inventory.nix` | `nixos` moves from `pc` `dev` `gaming` `netsa` `wife` to `server`; new `netif` and `router` instances; an `ingress` instance for home-only sites |
| home: `machines/nixos/` | new `disko.nix`; a new `facter.json` after the hardware change; `configuration.nix` loses the NVIDIA, CUDA, monitor, Flatpak and shared-drive parts and the networking shim |
| home: `deploy-address.nix` | **must change first.** It puts the machine's fixed home address on the link with the default route. On a router that is the WAN, the wrong side |
| home: docs | rewrite [nixos](nixos.md), its row in [Machines](index.md) and [Machines and networking](../fleet/index.md) |

The provider's identity values for the fiber stick go in 1Password. They
never go in this repo.

## Phases

Each phase ends in a state the house can stay in.

### 1. Check, before spending anything

- The provider's gateway reports a 1270 nm wavelength (XGS-PON). At
  1310 nm the line is GPON and this stick cannot work.
- Save the gateway's identity values and hardware address in
  1Password.
- Read the provider's terms. It may not allow or support this setup.
- Decide where wife and netsa work and play once this desktop is gone.
- Answer the [open questions](#open-questions).

**Stop here if** the line is not XGS-PON. The router still works behind the
provider's gateway: do phases 2 to 4 and leave out 5.

### 2. Back up and rebuild the hardware

- Copy off the home folders, the Steam library and the shared drive.
  Open a few files from the copy.
- Fit the power supply, the network card, the fan and the second drive.
  Take out the graphics card. Use only the new power supply's own
  cables.
- Set the BIOS, then run the memory test.
- Measure idle power at the wall. Estimate: 45 to 60 W.

### 3. Build the configuration

- Merge the PRs above. `check` passes on each.
- Run the router suite of clanServices with this machine's zones.
- Reinstall the machine with the new disk layout.
- Pull one drive and boot. Put it back and let the mirror repair.

### 4. Trial run behind the provider's gateway

The WAN is the onboard port, plugged into the gateway. The house stays on
the gateway's Wi-Fi; only test devices use the new network.

- Addresses, DNS and internet work over IPv4 and IPv6, wired and on
  Wi-Fi.
- The Omada controller finds and manages the access point.
- A deploy from another machine works, and a reboot comes back alone.
- Pull the power. Everything returns with no hands.
- A port scan from outside finds nothing.
- One week with no trouble. Then the house moves to the new Wi-Fi.

### 5. Move the fiber to the stick

At a quiet time, with phone data as a spare connection.

- Put the identity values in the stick and change its default password.
- Unplug the gateway. Move the fiber. Never look into the fiber end.
- Move the WAN to port 1, at a fixed 10G, with the gateway's hardware
  address.
- Internet works; the speed is what the plan promises; IPv6 arrives.
- The stick's temperature stays steady for a day.
- If the home's public addresses changed, update them in secrets and
  deploy euc-hel-0. Its CrowdSec never bans the home by that address.

**Roll back:** switch the stick off, plug the fiber back into the gateway,
put the WAN back on the onboard port. Keep the gateway for good.

### 6. After a few stable weeks

- Alerts for: internet down, a drive out of the mirror, disk nearly
  full, high temperature.
- Zones for smart-home devices and guests.
- Decide whether any service should be reachable from the internet.

## Known gaps

| Gap | Effect |
| --- | --- |
| `router` has no IPv4 port forward | a game server at home is not reachable over IPv4. Web sites can go through `ingress` |
| `router` has no mDNS reflector | casting and AirPlay do not cross zones: one more reason to start with one |
| `router` has no second WAN | no automatic backup connection |
| `netif` allows one IPv4 mode per link | the WAN gets its address by DHCP, so it cannot also hold a fixed address to reach the stick's own web page. Needs a way in, or a laptop when the stick must be changed |
| The network card checks SFP+ modules | it may log the stick as unsupported. Harmless if the link comes up. If it does not: fix the speed at 10G first; as a last resort, unlock the card's firmware, which can break it |
| clanServices D255 | says the home router comes after the cloud cluster. This plan moves it up, so that row needs the owner's decision |

## Risks

| Risk | What limits it |
| --- | --- |
| The provider changes something and the stick stops | the gateway stays ready to plug back in |
| The router dies and the house is offline | mirror, UPS, the gateway as a spare, the configuration in git |
| A bad deploy cuts off the network | `netif` goes back to the last network that worked. Keep a screen and keyboard near |
| The LAN uses the same addresses as the stick or the gateway | pick a LAN network that differs from both |
| More services slowly make the router fragile | the rules above; heavy things go to another machine |

## Open questions

1. Is the line XGS-PON?
2. Which machine takes over the desktop and gaming work?
3. Free mirror with the 500 GB SATA SSD, or buy a second NVMe drive?
4. Does the 2 TB hard drive stay in the router as shared storage, or move?
   Moving it saves power and keeps the router simple.
5. Does the home router go ahead of the cloud cluster (D255)?
6. Which home services get a name and HTTPS on day one?

## Sources

- clanServices: `services/router`, `services/netif`, `services/ingress`,
  `specs/gateway.md`, `specs/decisions.md`
- [MSI Z270 MPOWER GAMING TITANIUM data sheet](https://storage-asset.msi.com/datasheet/mb/us/Z270-MPOWER-GAMING-TITANIUM.pdf)
- [Intel: modules and cables for the X710](https://intel.com/content/www/us/en/support/articles/000007045.html)
- [PON wiki: connection problems with SFP+ fiber sticks](https://pon.wiki/guides/troubleshoot-connectivity-issues-with-the-was-110-or-x-onu-sfpp/)
- [Omada controller container](https://github.com/mbentley/docker-omada-controller)
