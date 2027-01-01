<h1><img src="internal/docs/assets/mt.svg" alt="" width="32" height="32"> mt</h1>

Run [MicroShift](https://github.com/openshift/microshift) clusters inside rootful Podman containers.
By default, each cluster gets its own network, loop-device backed LVM storage for TopoLVM, and a kubeconfig. Workers can be added when multi-node operation is needed.

Verified on Linux (Fedora / RHEL). Best-effort support on macOS via rootful Podman machine.
The OKD web console is supported only on amd64.

## Installation

The installer detects Linux or macOS and the amd64 or arm64 architecture, then
downloads and verifies the matching release archive:

```
curl -fsSL https://mt.thoughtexpo.com/install.sh | sh
```

Pin an exact release tag or set `INSTALL_DIR` to change the destination
directory. For example, install `v0.1.1` into `$HOME/bin`:

```
curl -fsSL https://mt.thoughtexpo.com/install.sh |
  VERSION=v0.1.1 INSTALL_DIR="$HOME/bin" sh
```

Install the latest build from the `forge` branch with `VERSION=nightly`:

```
curl -fsSL https://mt.thoughtexpo.com/install.sh | VERSION=nightly sh
```

List available releases without installing:

```
curl -fsSL https://mt.thoughtexpo.com/install.sh | sh -s -- --list
```

Or build from source:

```
git clone -b main https://github.com/leelavg/mt
cd mt
make build
```

## Quick start

### One-time setup

**Linux:** Configure the required privileged commands once:

```console
mt ops sudoers create
```

**macOS:** Initialize a rootful Podman machine once. If you do not already have
one, run:

```console
podman machine init --rootful
```

Start the machine whenever you use mt:

```console
podman machine start
```

### Create a cluster

```console
mt cluster create              # create cluster with default name
mt cluster kubeconfig          # outputs the cluster kubeconfig to stdout
kubectl get nodes              # save above config and run cluster operations

mt docs                        # for all the cli commands and args
mt docs --skill                # driving mt using any of your agents
mt docs --examples             # samples for specific scenarios
```

## Demo

<a class="mt-demo-thumbnail" href="https://mt.thoughtexpo.com/#demo">
  <img src="site/mt-demo-thumbnail.jpg" alt="Open the mt documentation and demo">
</a>

<video id="mt-demo-video" controls preload="metadata" width="100%">
  <source src="https://github.com/leelavg/mt/releases/download/v0.0.3/mt-demo.webm" type="video/webm">
  <a href="https://github.com/leelavg/mt/releases/download/v0.0.3/mt-demo.webm">Download the demo video</a>
</video>

[Download the demo video](https://github.com/leelavg/mt/releases/download/v0.0.3/mt-demo.webm)

<details>
<summary>Video outline</summary>
<br>
This unedited video gives an overview of mt. Timestamps are approximate. In a few places, I say “args” when I mean “flags.”

- By 5 min: Cluster creation and flags
- By 10 min: Storage and network options, subcommands, and flags
- By 15 min: Resource usage and single-run commands
- By 20 min: Networking operations, peering, attachment, and extra NICs
- By 25 min: Multus networking for overlapping networks and VLAN grouping
- By 30 min: Commands run internally for a single CLI invocation
</details>

## Testing

Run the suite on a clean Linux host with rootful Podman, `kubectl`, and sudoers
created against the built binary:

```
MT_BIN=./bin/mt perl tests.pl --upto 8
```

Levels 4-7 require a local `tests.conf`, copied from `tests.conf.example`.
Run the config-free levels 0-3 and 8 together, reusing the same clusters:

```
MT_BIN=./bin/mt perl tests.pl --without-odf
```

Run one level from a clean slate, including only that level's setup:

```
MT_BIN=./bin/mt perl tests.pl --level 6
```

See all test options with:

```
./tests.pl -h
```

Suite output, command output, and executed mt commands are logged to
`/tmp/mt-test/stdout.log`, `/tmp/mt-test/tests.log`, and
`/tmp/mt-test/cmds.log`, respectively.

## Command reference

See [internal/docs/cli.md](internal/docs/cli.md) for the full command reference,
or run `mt docs` to print it.

For development setup and design notes, see [dev.md](dev.md). For what is planned and what is done, see the [devlog](internal/docs/devlog.txt).

## FAQ

<details>
<summary>How do I access cluster routes from my host?</summary>
<br>
IPs and Domain names mentioned are for default values, edit as per your cluster settings.

Routes use a cluster-specific base domain, for a cluster named `demo` it's `metrics.apps.demo.mt.test`, and need DNS resolution to the cluster node IP. Find your cluster's node IP:

```bash
kubectl get nodes -o wide | grep 172.20
```

Choose your setup method (replace `172.20.0.11` with your actual node IP):

**Linux with NetworkManager + dnsmasq:**
```bash
echo 'address=/apps.demo.mt.test/172.20.0.11' | sudo tee /etc/NetworkManager/dnsmasq.d/mt.conf

sudo nmcli general reload dns-full
curl -k https://metrics.apps.demo.mt.test/metrics
```

**Linux with standalone dnsmasq:**
```bash
echo 'address=/apps.demo.mt.test/172.20.0.11' | sudo tee /etc/dnsmasq.d/mt.conf

sudo systemctl reload dnsmasq
curl -k https://metrics.apps.demo.mt.test/metrics
```

**Linux with systemd-resolved:**
```bash
sudo install -d /etc/systemd/resolved.conf.d
sudo tee /etc/systemd/resolved.conf.d/mt.conf >/dev/null <<'EOF'
[Resolve]
DNS=172.20.0.11
Domains=~apps.demo.mt.test
EOF
sudo systemctl restart systemd-resolved
curl -k https://metrics.apps.demo.mt.test/metrics
```

**Linux / macOS:**
```bash
echo '172.20.0.11 metrics.apps.demo.mt.test' | sudo tee -a /etc/hosts
curl -k https://metrics.apps.demo.mt.test/metrics
```

Or use `curl --resolve` (no `/etc/hosts` edit):
```bash
curl -k --resolve metrics.apps.demo.mt.test:443:172.20.0.11 https://metrics.apps.demo.mt.test/metrics
```

**Cleanup:**
```bash
sudo rm -f /etc/NetworkManager/dnsmasq.d/mt.conf /etc/dnsmasq.d/mt.conf
sudo rm -f /etc/systemd/resolved.conf.d/mt.conf
sudo nmcli general reload dns-full || sudo systemctl reload dnsmasq
sudo systemctl restart systemd-resolved
```
</details>

<details>
<summary>How do I access the console from another machine?</summary>
<br>
Use an SSH local port forward to reach the cluster node from your workstation. This does not require opening a console port in the cluster host's firewall.

On your workstation, set the cluster name and an SSH config alias for its host. The commands find the route host and control-node address from the cluster:

```bash
CLUSTER=micro # change to your cluster name
SSH_HOST=your-ssh-alias
NODE="${CLUSTER}-0"
ROUTE_HOST=$(ssh "$SSH_HOST" "sudo podman exec $NODE oc get route console -n openshift-console -o jsonpath='{.status.ingress[0].host}'")
NODE_IP=$(ssh "$SSH_HOST" "sudo podman exec $NODE oc get node $NODE -o jsonpath='{.status.addresses[?(@.type==\"InternalIP\")].address}'")
printf '127.0.0.1 %s\n' "$ROUTE_HOST" | sudo tee -a /etc/hosts
printf 'Open https://%s:8443\n' "$ROUTE_HOST"
ssh -N -L "8443:${NODE_IP}:443" "$SSH_HOST"
```

Leave SSH running and open `https://${ROUTE_HOST}:8443`. Retrieve both login values from the cluster:

```bash
ssh "$SSH_HOST" "sudo podman exec $NODE oc get secret console-auth -n openshift-console -o jsonpath='{.data.username}'" | base64 -d; echo
ssh "$SSH_HOST" "sudo podman exec $NODE oc get secret console-auth -n openshift-console -o jsonpath='{.data.password}'" | base64 -d; echo
```

Remove the `/etc/hosts` entry when finished.
</details>

<details>
<summary>Why dnsmasq instead of in-cluster DNS?</summary>
<br>
Podman's aardvark-dns only resolves container names, not in-cluster routes. It has no upstream config to forward to CoreDNS. The router on node IP `172.20.0.11` handles SNI dispatch, so dnsmasq just needs to answer `*.apps.demo.mt.test` with that IP.
</details>

<details>
<summary>System reboots with "watchdog did not stop!" in journal</summary>
<br>

**Symptom:** Machine reboots hard during cluster creation, especially with multiple clusters. Journal shows:
```
kernel: watchdog: watchdog0: watchdog did not stop!
kernel: watchdog0: pretimeout event
```

**Cause:** Cluster startup causes heavy disk I/O. Real-time antivirus/EDR scanning processes (e.g., `wdavdaemon` from Microsoft Defender) scan this I/O, causing kernel stalls. On encrypted drives, the encryption/decryption overhead compounds the scanning load. Hardware watchdog (`iTCO_wdt`, 30-second heartbeat) assumes OS is frozen and forces hard reboot.

**Fix:** Exclude container storage and microshift processes from real-time scanning:

```bash
# Exclude container storage (all clusters)
sudo mdatp exclusion folder add --path "/var/lib/containers"

# Exclude cluster LVM backing files (optional, for extra safety)
mt cluster config --name cluster-name | grep lvm-disk
# Example: lvm-disk: /home/user/.config/mt/cluster-name/cluster-name.img
sudo mdatp exclusion folder add --path "/home/user/.config/mt"

# Exclude microshift processes
sudo mdatp exclusion process add --name microshift
sudo mdatp exclusion process add --name microshift-etcd

# Restart mdatp
sudo systemctl restart mdatp
```

If using different scanning software (ClamAV, Sophos, etc.), add equivalent exclusions for `/var/lib/containers` and the cluster config directory.

Etcd data is stored in Podman's container storage. Exclude its configured storage directory from scanning.

**Last resort:** If exclusions don't work and reboots persist, blacklist the hardware watchdog entirely:

```bash
echo "blacklist iTCO_wdt" | sudo tee /etc/modprobe.d/disable-watchdog.conf
echo "blacklist intel_oc_wdt" | sudo tee -a /etc/modprobe.d/disable-watchdog.conf
sudo modprobe -r iTCO_wdt
sudo modprobe -r intel_oc_wdt
```

Disables hardware watchdog completely. wdavdaemon falls back to software watchdog. Safe for development.

**Why not fixed in mt:** Real-time scanning is a host-level security feature. The exclusion must be configured on the host.
</details>

<details>
<summary>Kindnet crashes with "Extension comment revision 0 not supported"</summary>
<br>

Kindnet's masquerade rules use the iptables comment match. The Linux kernel running Podman must provide the `xt_comment` module. On CentOS Stream 10, install the module package matching the running kernel and load it:

```bash
sudo dnf install "kernel-modules-extra-$(uname -r)"
sudo modprobe xt_comment
```

Confirm it is available with `modinfo xt_comment`. Then delete the crashing kindnet pod so its DaemonSet recreates it:

```bash
kubectl -n kube-kindnet delete pod <kindnet-pod>
```

For Podman Machine, install and load the module inside the VM that runs Podman. The host operating system's kernel is not used by the cluster containers.
</details>

## Contributing

Bug reports and suggestions are welcome via [issues](https://github.com/leelavg/mt/issues). This is a personal project with a focused scope and occasional history rewrites for now, so pull requests are not being accepted at this time.

## Acknowledgements

None of this would exist without the incredible work at [MicroShift](https://github.com/microshift-io/microshift).

Thanks to [Anika](https://github.com/AnikaYadav1) and [Tara](https://github.com/taraasrita10) for sourcing df shims and carrying out the proof of concept under guidance.

Thanks to all the folks whose shared knowledge is archived in OpenAI Luna, Claude Sonnet/Haiku and IBM Bob agents which made the timeline shorter.

## License

Apache 2.0. See [LICENSE](LICENSE).
