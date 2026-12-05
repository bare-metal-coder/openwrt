# OpenWrt for the Flint 3e (GL.iNet GL-BE6500, IPQ5332) — fork notes

This repository is a fork of [openwrt/openwrt](https://github.com/openwrt/openwrt) that carries the
IPQ53xx / GL-BE6500 series. Upstream's `README.md` is untouched; everything fork-specific is in this file and in
`flint3e-tools/`. A downstream firmware build pins one commit of this repository.

The tree is GPL: anyone who distributes an image built from it must offer the matching source.

## Branches and tags

| Ref | What it is |
|---|---|
| `flint3e-support-legacy` (branch) | Mirror of `JiaY-shi/openwrt` `flint3e-support` at `380e33a58f3380bcaecb893c4500b0f2e849fe56` (2026-11-11, kernel 6.18.60). The old pin; rollback base. Never rewritten. |
| `pin-380e33a` (tag) | Same commit, so the old pin survives even if the third-party fork is force-pushed or deleted. |
| `flint3e-next` (branch) | The series rebased onto current openwrt `main`. Rebased (force-pushed) at every sync. |

## Current base

| Item | Value |
|---|---|
| Upstream base | openwrt `main` at `ea42d87528432eabb9bb6aa28634a8de3a748a97` ("odhcpd: create /tmp/odhcpd in the init script"), fetched 2026-12-05 PST |
| Kernel | 6.18.66; mac80211 backports 7.2; hostapd `831364bf02` |
| Source series | the 73 commits `dd72c4c198..380e33a58f` of `JiaY-shi/openwrt` `flint3e-support` |
| Carried | 71 commits, cherry-picked in order with `-x` (author kept; each message names the original sha) |
| Dropped | `34a6f316cd` fstools: skip raw NAND devices already attached to UBI (superseded by fstools `b5f65a44`, pulled in by openwrt `e9e50121a5`; it applied with fuzz and would have added the check twice). `380e33a58f` qualcommbe: add support for GL.iNet GL-BE9300 (not the target device). |
| Conflicts | `5e3d4d328c` (U7 Pro XGS): `package/firmware/ipq-wifi/Makefile`, both entries kept, `ubnt_u7-pro-xgs` before `ubnt_unifi-6-pro`. `680bc8c145` (ath12k four-address peers): `package/kernel/mac80211/Makefile` `PKG_RELEASE` 20 (upstream) / 19 (fork) resolved to 21. |
| Fork commits on top | renumber to the 3000 block; EDMA refresh; kernel fuzz refresh; ath12k refresh; hostapd refresh; this README and `flint3e-tools/apply-test.sh` |

## Acceptance rule for every rebase

Every patch applies with **0 FAIL, 0 fuzz, 0 "previously applied"**, in OpenWrt order, on the target kernel version,
with GNU patch 2.8.1 (the version `tools/patch` builds). `flint3e-tools/apply-test.sh` checks exactly this for the
kernel (generic backport, pending, hack, then `qualcommbe/patches-6.18`, after copying `files*`), mac80211
(backports, patch dirs in `Build/Patch` order) and hostapd (`src/` overlay, then `patches/`). Offsets are allowed.

```
# in a Linux container (case-sensitive filesystem), with pristine sources unpacked in $PRISTINE:
#   linux-6.18.<N>/  backports-<ver>/  hostap-git/   (hashes checked against the Makefiles)
PATCH=/opt/patch/bin/patch flint3e-tools/apply-test.sh "$TREE" "$PRISTINE" "$WORK" all
# ends with: TOTAL fail=0 fuzz=0 dup=0   (exit 0)
```

Refresh a failing or fuzzy patch with quilt (OpenWrt style: `QUILT_REFRESH_ARGS="--no-timestamps --no-index -p ab"`,
`QUILT_DIFF_OPTS="-p"`), never by hand-editing hunk headers.

## Rebase checklist

Cadence: **every 2 weeks**, and **additionally whenever an upstream watch flags a
relevant commit** (qualcommbe, generic 6.18 patches, mac80211/ath12k, hostapd, wifi-scripts, fstools,
linux-firmware, or a new commit on `JiaY-shi/openwrt` `flint3e-support`). Rebase, never merge.

1. [ ] `git fetch origin main` (openwrt) and `git fetch fork flint3e-support` (JiaY-shi). Pick the upstream sha: the
       latest `main` commit whose upstream CI is green, not a moving head. Record it and the date (PST).
2. [ ] Read the upstream log since the last base for the areas above. For **every** fork patch, check whether
       upstream now carries the same fix (a merged PR among #23161, #25185, #26122, #24178, #24191, #25569, a
       backport, a package bump). Drop superseded commits; a superseded patch can still apply silently (fstools
       case).
3. [ ] New JiaY-shi commits: cherry-pick them into the series (`-x`), do not merge.
4. [ ] `git checkout -b flint3e-next-<date> <upstream sha>`; `git cherry-pick -x` the series (or
       `git rebase --onto <new base> <old base> flint3e-next`). Resolve list/`PKG_RELEASE` conflicts; bump
       `PKG_RELEASE` above upstream's when a package's patch content changes.
5. [ ] Keep fork kernel patches in the 3000 block (rules below). A new fork kernel patch takes the next free number
       in its group and must sort after every upstream patch it depends on.
6. [ ] Run `flint3e-tools/apply-test.sh` (about 5 min). Refresh every FAIL / FUZZ / DUP with quilt until it ends with
       `TOTAL fail=0 fuzz=0 dup=0`.
7. [ ] Anything beyond a context refresh (an upstream change in the same logic, for example EDMA concurrency,
       hostapd MLD state, ath12k peer handling) is a judgement call: write it in the commit message **and** in
       "Refresh notes" below, and ask for review by the owner of that area.
8. [ ] Check the downstream firmware build's patches against the new tree (`git apply --check` of `patches/0001`-`0004`, then
       the kernel apply test with its kernel patches and `patches/mac80211/*` added).
9. [ ] Compile: at least `target/linux/compile` and `package/kernel/mac80211/compile`; a full image build with the
       downstream firmware configs when time allows.
10. [ ] `git range-diff <old base>..<old head> <new base>..<new head>` and attach it to the review.
11. [ ] Tag the result `flint3e-YYYYMMDD-<upstream7>`, push the branch and tag to this repository.
12. [ ] Hand the sha to the downstream firmware build (`fork.env`: `FORK_URL`, `FORK_BRANCH`, `FORK_SHA`,
        `UPSTREAM_BASE`) via a test-branch PR; production moves only after the test build, flash and soak pass.
13. [ ] Update "Current base", the mapping table (if numbers changed) and "Refresh notes" in this file.

## Kernel patch numbering (`target/linux/qualcommbe/patches-6.18`)

Upstream qualcommbe patches use `03xx`-`04xx` and grow there. The fork's own patches used to share prefixes with
them (`0362`, `0368`, `0370`, `0410`) and sorted before upstream's EDMA fixes `0368`/`0370`, which made the fork's
EDMA patches fail. All fork-added patches now live in **3000-3999**, keeping their relative order:

| Old range | New range | Group |
|---|---|---|
| `03NN` (0362-0386) | `30NN` | IPQ5332 platform: dts, NSSCC, PCS/PPE, PCIe2 |
| `04NN` (0410) | `31NN` | EDMA Rx fix |
| `05NN[-MM]` (0500-0545) | `32NN[-MM]` | PPE bridge / L3 / tunnel / VP offload, EDMA hardening (3231-3235), Direct Switch (3242-3245) |
| `2000-MM` | `3300-MM` | TMEL mailbox, SCM, WCSS secure PIL, q6 nodes, CMN PLL, QPIC, USB3 UNIPHY |
| `2001-MM` | `3301-MM` | DSA VLAN tags |

Upstream patches the fork modifies in place (`0326`-`0329`, `0331`, `0342`, PPE refresh after the IPQ5424 backport)
keep their upstream numbers. Generic patches stay in their upstream directories (`backport-6.18` `707-xx`,
`pending-6.18` `512`-`515`, `hack-6.18` `767`-`769`, `779-01`).

The downstream firmware's EDMA Tx stop/wake follow-up (`0547-...close-the-Tx-queue-stop-wake-races.patch`) must be
renamed into this block (for example `3247-...`). At `0547` it sorts **before** the fork's `32xx` EDMA series, i.e.
before `3235` makes `avail_desc` an `atomic_t`, which it needs (there it applies only with fuzz, and its `atomic_read()` of
`avail_desc` would meet a plain `u32`). At `3247` it applies with 0 fuzz.

### Mapping table (old number → new number → subject)

| Old file | New file | Subject |
|---|---|---|
| `0362-arm64-dts-qcom-ipq5332-add-pwm-node.patch` | `3062-arm64-dts-qcom-ipq5332-add-pwm-node.patch` | arm64: dts: qcom: ipq5332: add pwm node |
| `0363-arm64-dts-qcom-ipq5332-add-mdio-device-tree.patch` | `3063-arm64-dts-qcom-ipq5332-add-mdio-device-tree.patch` | arm64: dts: qcom: ipq5332: Add MDIO device tree |
| `0364-dt-bindings-clock-ipq5332-add-definition-for-gpll0-out-aux-clock.patch` | `3064-dt-bindings-clock-ipq5332-add-definition-for-gpll0-out-aux-clock.patch` | dt-bindings: clock: ipq5332: add definition for GPLL0_OUT_AUX clock |
| `0365-clk-qcom-ipq5332-add-gpll0-out-aux-clock.patch` | `3065-clk-qcom-ipq5332-add-gpll0-out-aux-clock.patch` | clk: qcom: ipq5332: add gpll0_out_aux clock |
| `0366-dt-bindings-clock-add-qualcomm-ipq5332-nsscc-clock-and-reset-definitions.patch` | `3066-dt-bindings-clock-add-qualcomm-ipq5332-nsscc-clock-and-reset-definitions.patch` | dt-bindings: clock: add Qualcomm IPQ5332 NSSCC clock and reset definitions |
| `0367-dt-bindings-interconnect-update-master-slave-id-list.patch` | `3067-dt-bindings-interconnect-update-master-slave-id-list.patch` | dt-bindings: interconnect: Update master/slave id list |
| `0368-clk-qcom-ipq5332-add-couple-of-more-interconnects.patch` | `3068-clk-qcom-ipq5332-add-couple-of-more-interconnects.patch` | clk: qcom: ipq5332: Add couple of more interconnects |
| `0369-clk-qcom-add-nss-clock-controller-driver-for-qualcomm-ipq5332.patch` | `3069-clk-qcom-add-nss-clock-controller-driver-for-qualcomm-ipq5332.patch` | clk: qcom: add NSS clock Controller driver for Qualcomm IPQ5332 |
| `0370-arm64-dts-qcom-ipq5332-add-support-for-the-nsscc.patch` | `3070-arm64-dts-qcom-ipq5332-add-support-for-the-nsscc.patch` | arm64: dts: qcom: ipq5332: add support for the NSSCC |
| `0371-net-pcs-qcom-ipq9574-add-IPQ5332-support.patch` | `3071-net-pcs-qcom-ipq9574-add-IPQ5332-support.patch` | net: pcs: qcom-ipq9574: add IPQ5332 support |
| `0372-arm64-dts-qcom-ipq5332-add-PPE-and-PCS-nodes.patch` | `3072-arm64-dts-qcom-ipq5332-add-PPE-and-PCS-nodes.patch` | arm64: dts: qcom: ipq5332: add upstream PPE and PCS nodes |
| `0373-clk-qcom-nsscc-ipq5332-Attach-required-NSSNOC-clock-to-PM-domain.patch` | `3073-clk-qcom-nsscc-ipq5332-Attach-required-NSSNOC-clock-to-PM-domain.patch` | clk: qcom: nsscc-ipq5332: attach required NSSNOC clocks to PM domain |
| `0374-arm64-dts-qcom-ipq5332-add-required-NSSNOC-clocks-to-nss-node.patch` | `3074-arm64-dts-qcom-ipq5332-add-required-NSSNOC-clocks-to-nss-node.patch` | arm64: dts: qcom: ipq5332: add NSS fabric clocks to nsscc |
| `0375-net-ethernet-qualcomm-ppe-reset-all-EDMA-controls.patch` | `3075-net-ethernet-qualcomm-ppe-reset-all-EDMA-controls.patch` | net: ethernet: qualcomm: ppe: reset all EDMA controls |
| `0376-dt-bindings-net-qcom-ipq9574-ppe-Add-IPQ5332-support.patch` | `3076-dt-bindings-net-qcom-ipq9574-ppe-Add-IPQ5332-support.patch` | dt-bindings: net: qcom,ipq9574-ppe: Add IPQ5332 support |
| `0377-docs-networking-Document-IPQ5332-as-a-supported-SoC.patch` | `3077-docs-networking-Document-IPQ5332-as-a-supported-SoC.patch` | docs: networking: Document IPQ5332 as a supported SoC |
| `0378-net-ethernet-qualcomm-ppe-Add-platform-support-for-IPQ5332.patch` | `3078-net-ethernet-qualcomm-ppe-Add-platform-support-for-IPQ5332.patch` | net: ethernet: qualcomm: ppe: Add platform support for IPQ5332 |
| `0379-net-ethernet-qualcomm-ppe-Add-IPQ5332-BM-buffer-configuration.patch` | `3079-net-ethernet-qualcomm-ppe-Add-IPQ5332-BM-buffer-configuration.patch` | net: ethernet: qualcomm: ppe: Add IPQ5332 BM buffer configuration |
| `0380-net-ethernet-qualcomm-ppe-Add-IPQ5332-QM-configuration.patch` | `3080-net-ethernet-qualcomm-ppe-Add-IPQ5332-QM-configuration.patch` | net: ethernet: qualcomm: ppe: Add IPQ5332 QM configuration |
| `0381-net-ethernet-qualcomm-ppe-Add-IPQ5332-scheduler-resource-configuration.patch` | `3081-net-ethernet-qualcomm-ppe-Add-IPQ5332-scheduler-resource-configuration.patch` | net: ethernet: qualcomm: ppe: Add IPQ5332 scheduler resource configuration |
| `0382-net-ethernet-qualcomm-ppe-Add-IPQ5332-scheduler-configuration.patch` | `3082-net-ethernet-qualcomm-ppe-Add-IPQ5332-scheduler-configuration.patch` | net: ethernet: qualcomm: ppe: Add IPQ5332 scheduler configuration |
| `0383-net-ethernet-qualcomm-ppe-Add-IPQ5332-counter-debugfs-support.patch` | `3083-net-ethernet-qualcomm-ppe-Add-IPQ5332-counter-debugfs-support.patch` | net: ethernet: qualcomm: ppe: Add IPQ5332 counter debugfs support |
| `0384-net-ethernet-qualcomm-Add-IPQ5332-EDMA-support.patch` | `3084-net-ethernet-qualcomm-Add-IPQ5332-EDMA-support.patch` | net: ethernet: qualcomm: Add IPQ5332 EDMA support |
| `0385-phy-qcom-uniphy-pcie-28lp-add-shared-reset-and-mux-mode-support.patch` | `3085-phy-qcom-uniphy-pcie-28lp-add-shared-reset-and-mux-mode-support.patch` | phy: qcom: uniphy-pcie-28lp: add shared reset and mux mode support |
| `0386-arm64-dts-qcom-ipq5332-add-pcie2-uniphy-and-controller-nodes.patch` | `3086-arm64-dts-qcom-ipq5332-add-pcie2-uniphy-and-controller-nodes.patch` | arm64: dts: qcom: ipq5332: add PCIe2 UNIPHY and controller nodes |
| `0410-net-ethernet-qualcomm-ppe-fix-freed-skb-reuse-in-rx-reaping.patch` | `3110-net-ethernet-qualcomm-ppe-fix-freed-skb-reuse-in-rx-reaping.patch` | net: ethernet: qualcomm: ppe: harden Rx buffer lifecycle |
| `0500-01-net-ethernet-qualcomm-ppe-add-per-soc-variant-framework.patch` | `3200-01-net-ethernet-qualcomm-ppe-add-per-soc-variant-framework.patch` | net: ethernet: qualcomm: ppe: add a per-SoC variant framework |
| `0500-02-net-ethernet-qualcomm-ppe-add-l2-bridge-config-helpers.patch` | `3200-02-net-ethernet-qualcomm-ppe-add-l2-bridge-config-helpers.patch` | net: ethernet: qualcomm: ppe: add L2 bridge configuration helpers |
| `0500-03-net-ethernet-qualcomm-ppe-prepare-edma-for-bridge-offload.patch` | `3200-03-net-ethernet-qualcomm-ppe-prepare-edma-for-bridge-offload.patch` | net: ethernet: qualcomm: ppe: prepare EDMA ports for bridge offload |
| `0500-04-net-ethernet-qualcomm-ppe-add-switchdev-bridge-offload.patch` | `3200-04-net-ethernet-qualcomm-ppe-add-switchdev-bridge-offload.patch` | net: ethernet: qualcomm: ppe: add switchdev based bridge offload |
| `0501-net-ethernet-qualcomm-ppe-handle-fdb-events.patch` | `3201-net-ethernet-qualcomm-ppe-handle-fdb-events.patch` | net: ethernet: qualcomm: ppe: handle FDB events for offloaded bridges |
| `0502-net-ethernet-qualcomm-ppe-trap-bpdu-to-cpu.patch` | `3202-net-ethernet-qualcomm-ppe-trap-bpdu-to-cpu.patch` | net: ethernet: qualcomm: ppe: trap BPDUs to the CPU port |
| `0503-net-ethernet-qualcomm-ppe-report-learned-fdb-to-bridge.patch` | `3203-net-ethernet-qualcomm-ppe-report-learned-fdb-to-bridge.patch` | net: ethernet: qualcomm: ppe: report learned FDB entries to the bridge |
| `0504-net-ethernet-qualcomm-ppe-offload-bridge-port-flags.patch` | `3204-net-ethernet-qualcomm-ppe-offload-bridge-port-flags.patch` | net: ethernet: qualcomm: ppe: offload bridge port flags |
| `0505-01-net-ethernet-qualcomm-ppe-add-vlan-config-helpers.patch` | `3205-01-net-ethernet-qualcomm-ppe-add-vlan-config-helpers.patch` | net: ethernet: qualcomm: ppe: add VLAN configuration helpers |
| `0505-02-net-ethernet-qualcomm-ppe-offload-vlan-aware-bridges.patch` | `3205-02-net-ethernet-qualcomm-ppe-offload-vlan-aware-bridges.patch` | net: ethernet: qualcomm: ppe: offload VLAN-aware bridges |
| `0505-03-net-ethernet-qualcomm-ppe-age-out-learned-fdb-entries.patch` | `3205-03-net-ethernet-qualcomm-ppe-age-out-learned-fdb-entries.patch` | net: ethernet: qualcomm: ppe: age out learned FDB entries |
| `0505-04-net-ethernet-qualcomm-ppe-offload-multicast-groups.patch` | `3205-04-net-ethernet-qualcomm-ppe-offload-multicast-groups.patch` | net: ethernet: qualcomm: ppe: offload multicast groups |
| `0505-05-net-ethernet-qualcomm-ppe-offload-tx-flooding.patch` | `3205-05-net-ethernet-qualcomm-ppe-offload-tx-flooding.patch` | net: ethernet: qualcomm: ppe: offload TX flooding of VLAN-unaware bridges |
| `0506-01-net-ethernet-qualcomm-ppe-add-l3-flow-engine-registers.patch` | `3206-01-net-ethernet-qualcomm-ppe-add-l3-flow-engine-registers.patch` | net: ethernet: qualcomm: ppe: add L3 flow engine registers |
| `0506-02-net-ethernet-qualcomm-ppe-add-l3-flow-engine.patch` | `3206-02-net-ethernet-qualcomm-ppe-add-l3-flow-engine.patch` | net: ethernet: qualcomm: ppe: add L3 flow engine accessors |
| `0507-01-net-ethernet-qualcomm-ppe-offload-netfilter-flowtables.patch` | `3207-01-net-ethernet-qualcomm-ppe-offload-netfilter-flowtables.patch` | net: ethernet: qualcomm: ppe: offload netfilter flowtables |
| `0507-02-net-ethernet-qualcomm-ppe-expose-flowtable-diagnostics.patch` | `3207-02-net-ethernet-qualcomm-ppe-expose-flowtable-diagnostics.patch` | net: ethernet: qualcomm: ppe: expose flowtable diagnostics |
| `0507-03-net-ethernet-qualcomm-ppe-bind-netfilter-flowtables.patch` | `3207-03-net-ethernet-qualcomm-ppe-bind-netfilter-flowtables.patch` | net: ethernet: qualcomm: ppe: bind netfilter flowtables |
| `0507-04-net-ethernet-qualcomm-ppe-expire-flows-of-link-down-ports.patch` | `3207-04-net-ethernet-qualcomm-ppe-expire-flows-of-link-down-ports.patch` | net: ethernet: qualcomm: ppe: expire flows of link-down ports |
| `0508-net-ethernet-qualcomm-ppe-offload-ipv6-flows.patch` | `3208-net-ethernet-qualcomm-ppe-offload-ipv6-flows.patch` | net: ethernet: qualcomm: ppe: offload IPv6 flows |
| `0509-net-ethernet-qualcomm-ppe-offload-pppoe-flows.patch` | `3209-net-ethernet-qualcomm-ppe-offload-pppoe-flows.patch` | net: ethernet: qualcomm: ppe: offload PPPoE flows |
| `0510-net-ethernet-qualcomm-ppe-offload-flows-of-vlan-uplinks.patch` | `3210-net-ethernet-qualcomm-ppe-offload-flows-of-vlan-uplinks.patch` | net: ethernet: qualcomm: ppe: offload flows of VLAN uplinks |
| `0514-01-net-ethernet-qualcomm-ppe-recognize-tunnel-flow-rules.patch` | `3214-01-net-ethernet-qualcomm-ppe-recognize-tunnel-flow-rules.patch` | net: ethernet: qualcomm: ppe: recognize tunnel flow rules |
| `0514-02-net-ethernet-qualcomm-ppe-add-tunnel-decap-transactions.patch` | `3214-02-net-ethernet-qualcomm-ppe-add-tunnel-decap-transactions.patch` | net: ethernet: qualcomm: ppe: add tunnel decap transactions |
| `0514-03-net-ethernet-qualcomm-ppe-add-tunnel-encap-transactions.patch` | `3214-03-net-ethernet-qualcomm-ppe-add-tunnel-encap-transactions.patch` | net: ethernet: qualcomm: ppe: add tunnel encap transactions |
| `0514-04-net-ethernet-qualcomm-ppe-add-dedicated-tunnel-ports.patch` | `3214-04-net-ethernet-qualcomm-ppe-add-dedicated-tunnel-ports.patch` | net: ethernet: qualcomm: ppe: add dedicated tunnel ports |
| `0514-05-net-ethernet-qualcomm-ppe-build-ipip6-tunnel-rows.patch` | `3214-05-net-ethernet-qualcomm-ppe-build-ipip6-tunnel-rows.patch` | net: ethernet: qualcomm: ppe: build IPIP6 tunnel rows |
| `0514-06-net-ethernet-qualcomm-ppe-offload-ds-lite-flows.patch` | `3214-06-net-ethernet-qualcomm-ppe-offload-ds-lite-flows.patch` | net: ethernet: qualcomm: ppe: offload DS-Lite flows |
| `0514-07-net-ethernet-qualcomm-ppe-offload-map-e-fmrs.patch` | `3214-07-net-ethernet-qualcomm-ppe-offload-map-e-fmrs.patch` | net: ethernet: qualcomm: ppe: offload MAP-E FMR flows |
| `0514-08-net-ethernet-qualcomm-ppe-compose-tunnel-underlays.patch` | `3214-08-net-ethernet-qualcomm-ppe-compose-tunnel-underlays.patch` | net: ethernet: qualcomm: ppe: compose tunnel underlays |
| `0514-09-net-ethernet-qualcomm-ppe-offload-ip6-lwt-tunnels.patch` | `3214-09-net-ethernet-qualcomm-ppe-offload-ip6-lwt-tunnels.patch` | net: ethernet: qualcomm: ppe: offload IP6 LWT tunnels |
| `0515-net-ethernet-qualcomm-ppe-offload-tbf-to-port-shapers.patch` | `3215-net-ethernet-qualcomm-ppe-offload-tbf-to-port-shapers.patch` | net: ethernet: qualcomm: ppe: offload root TBF qdiscs to the port shapers |
| `0517-01-net-ethernet-qualcomm-ppe-add-virtual-ports.patch` | `3217-01-net-ethernet-qualcomm-ppe-add-virtual-ports.patch` | net: ethernet: qualcomm: ppe: add virtual ports for non-PPE devices |
| `0517-02-net-ethernet-qualcomm-ppe-track-virtual-port-device-events.patch` | `3217-02-net-ethernet-qualcomm-ppe-track-virtual-port-device-events.patch` | net: ethernet: qualcomm: ppe: track virtual port device events |
| `0518-01-net-ethernet-qualcomm-ppe-offload-flows-to-virtual-ports.patch` | `3218-01-net-ethernet-qualcomm-ppe-offload-flows-to-virtual-ports.patch` | net: ethernet: qualcomm: ppe: offload flows egressing a virtual port |
| `0518-02-net-ethernet-qualcomm-ppe-deliver-virtual-port-flows-on-rx.patch` | `3218-02-net-ethernet-qualcomm-ppe-deliver-virtual-port-flows-on-rx.patch` | net: ethernet: qualcomm: ppe: deliver virtual port flows on receive |
| `0519-01-net-ethernet-qualcomm-ppe-route-virtual-port-ingress.patch` | `3219-01-net-ethernet-qualcomm-ppe-route-virtual-port-ingress.patch` | net: ethernet: qualcomm: ppe: give a virtual port a routable ingress |
| `0519-02-net-ethernet-qualcomm-ppe-inject-virtual-port-uplink.patch` | `3219-02-net-ethernet-qualcomm-ppe-inject-virtual-port-uplink.patch` | net: ethernet: qualcomm: ppe: inject a virtual port's uplink into the PPE |
| `0520-01-net-ethernet-qualcomm-ppe-intercept-virtual-port-uplink.patch` | `3220-01-net-ethernet-qualcomm-ppe-intercept-virtual-port-uplink.patch` | net: ethernet: qualcomm: ppe: intercept a virtual port's uplink |
| `0520-02-net-ethernet-qualcomm-ppe-harden-virtual-port-rx-and-teardown.patch` | `3220-02-net-ethernet-qualcomm-ppe-harden-virtual-port-rx-and-teardown.patch` | net: ethernet: qualcomm: ppe: harden virtual port RX and teardown |
| `0521-net-ethernet-qualcomm-ppe-document-hardware-offload.patch` | `3221-net-ethernet-qualcomm-ppe-document-hardware-offload.patch` | Documentation: networking: document Qualcomm PPE offload |
| `0522-net-ethernet-qualcomm-ppe-add-IPQ5332-MPPE-resource-limits.patch` | `3222-net-ethernet-qualcomm-ppe-add-IPQ5332-MPPE-resource-limits.patch` | net: ethernet: qualcomm: ppe: add IPQ5332 MPPE resource limits |
| `0523-net-ethernet-qualcomm-ppe-use-source-IP-flow-keys.patch` | `3223-net-ethernet-qualcomm-ppe-use-source-IP-flow-keys.patch` | net: ethernet: qualcomm: ppe: use source IP flow keys |
| `0524-net-ethernet-qualcomm-ppe-configure-ingress-virtual-port-L3.patch` | `3224-net-ethernet-qualcomm-ppe-configure-ingress-virtual-port-L3.patch` | net: ethernet: qualcomm: ppe: configure ingress virtual port L3 |
| `0525-net-ethernet-qualcomm-ppe-report-flow-rejection-stages.patch` | `3225-net-ethernet-qualcomm-ppe-report-flow-rejection-stages.patch` | net: ethernet: qualcomm: ppe: report flow rejection stages |
| `0526-net-ethernet-qualcomm-ppe-defer-for-nvmem-mac.patch` | `3226-net-ethernet-qualcomm-ppe-defer-for-nvmem-mac.patch` | net: ethernet: qualcomm: ppe: defer for NVMEM MAC |
| `0526a-net-ethernet-qualcomm-ppe-offload-flows-to-dsa-user-ports.patch` | `3226a-net-ethernet-qualcomm-ppe-offload-flows-to-dsa-user-ports.patch` | net: ethernet: qualcomm: ppe: offload flows through DSA user ports |
| `0526c-net-ethernet-qualcomm-ppe-write-complete-L3-binding-rows.patch` | `3226c-net-ethernet-qualcomm-ppe-write-complete-L3-binding-rows.patch` | net: ethernet: qualcomm: ppe: write complete L3 binding rows |
| `0528-net-ethernet-qualcomm-ppe-program-flow-path-mtu.patch` | `3228-net-ethernet-qualcomm-ppe-program-flow-path-mtu.patch` | net: ethernet: qualcomm: ppe: program the flow path MTU |
| `0529-net-ethernet-qualcomm-ppe-drain-flows-on-last-unbind.patch` | `3229-net-ethernet-qualcomm-ppe-drain-flows-on-last-unbind.patch` | net: ethernet: qualcomm: ppe: drain flows per released block |
| `0530-net-ethernet-qualcomm-ppe-keep-dsa-tag-on-punted-frames.patch` | `3230-net-ethernet-qualcomm-ppe-keep-dsa-tag-on-punted-frames.patch` | net: ethernet: qualcomm: ppe: keep the DSA tag on punted frames |
| `0531-net-ethernet-qualcomm-ppe-track-TX-DMA-mappings.patch` | `3231-net-ethernet-qualcomm-ppe-track-TX-DMA-mappings.patch` | net: ethernet: qualcomm: ppe: track TX DMA mappings |
| `0532-net-ethernet-qualcomm-ppe-harden-EDMA-lifecycle.patch` | `3232-net-ethernet-qualcomm-ppe-harden-EDMA-lifecycle.patch` | net: ethernet: qualcomm: ppe: harden EDMA lifecycle |
| `0533-net-ethernet-qualcomm-ppe-validate-RX-descriptors.patch` | `3233-net-ethernet-qualcomm-ppe-validate-RX-descriptors.patch` | net: ethernet: qualcomm: ppe: validate RX descriptors |
| `0534-net-ethernet-qualcomm-ppe-use-standard-NAPI-weights.patch` | `3234-net-ethernet-qualcomm-ppe-use-standard-NAPI-weights.patch` | net: ethernet: qualcomm: ppe: use standard NAPI weights |
| `0535-net-ethernet-qualcomm-ppe-reclaim-TX-descriptors-on.patch` | `3235-net-ethernet-qualcomm-ppe-reclaim-TX-descriptors-on.patch` | net: ethernet: qualcomm: ppe: reclaim TX descriptors on completion |
| `0536-net-ethernet-qualcomm-ppe-write-complete-L3-MAC-binding-rows.patch` | `3236-net-ethernet-qualcomm-ppe-write-complete-L3-MAC-binding-rows.patch` | net: ethernet: qualcomm: ppe: write complete L3 MAC binding rows |
| `0537-net-ethernet-qualcomm-ppe-offload-VLAN-aware-DSA-routing.patch` | `3237-net-ethernet-qualcomm-ppe-offload-VLAN-aware-DSA-routing.patch` | net: ethernet: qualcomm: ppe: offload VLAN-aware DSA routing |
| `0539-netfilter-flowtable-preserve-PPE-PPPoE-source-validation.patch` | `3239-netfilter-flowtable-preserve-PPE-PPPoE-source-validation.patch` | netfilter: flowtable: provide PPPoE ingress identity to PPE |
| `0540-net-ethernet-qualcomm-ppe-handle-service-DSA-tags.patch` | `3240-net-ethernet-qualcomm-ppe-handle-service-DSA-tags.patch` | net: ethernet: qualcomm: ppe: handle service DSA tags |
| `0541-net-ethernet-qualcomm-ppe-share-identical-next-hops.patch` | `3241-net-ethernet-qualcomm-ppe-share-identical-next-hops.patch` | net: ethernet: qualcomm: ppe: share identical next hops |
| `0542-net-ethernet-qualcomm-ppe-add-direct-switch-ring-transport.patch` | `3242-net-ethernet-qualcomm-ppe-add-direct-switch-ring-transport.patch` | net: ethernet: qualcomm: ppe: add native Direct Switch transport |
| `0543-net-ethernet-qualcomm-ppe-coalesce-DS-index-retries.patch` | `3243-net-ethernet-qualcomm-ppe-coalesce-DS-index-retries.patch` | net: ethernet: qualcomm: ppe: coalesce DS index retries |
| `0544-net-ethernet-qualcomm-ppe-wake-stalled-DS-refill.patch` | `3244-net-ethernet-qualcomm-ppe-wake-stalled-DS-refill.patch` | net: ethernet: qualcomm: ppe: wake stalled DS refill on WLAN returns |
| `0545-net-ethernet-qualcomm-ppe-expose-DS-availability.patch` | `3245-net-ethernet-qualcomm-ppe-expose-DS-availability.patch` | net: ethernet: qualcomm: ppe: expose DS transport availability |
| `2000-01-mailbox-tmelite-qmp-Introduce-TMEL-QMP-mailbox-drive.patch` | `3300-01-mailbox-tmelite-qmp-Introduce-TMEL-QMP-mailbox-drive.patch` | mailbox: tmelite-qmp: Introduce TMEL QMP mailbox driver |
| `2000-02-firmware-qcom_scm-ipq5332-add-support-to-pass-metada.patch` | `3300-02-firmware-qcom_scm-ipq5332-add-support-to-pass-metada.patch` | firmware: qcom_scm: ipq5332: add support to pass metadata size |
| `2000-03-remoteproc-qcom-add-hexagon-based-WCSS-secure-PIL-dr.patch` | `3300-03-remoteproc-qcom-add-hexagon-based-WCSS-secure-PIL-dr.patch` | remoteproc: qcom: retain secure WCSS lifecycle fixes |
| `2000-04-remoteproc-qcom-q6v5-read-crash-reason-from-remote-smem.patch` | `3300-04-remoteproc-qcom-q6v5-read-crash-reason-from-remote-smem.patch` | remoteproc: qcom: q6v5: read WCSS crash reason from remote SMEM |
| `2000-05-remoteproc-qcom-wcss-refresh-userpd-bootargs.patch` | `3300-05-remoteproc-qcom-wcss-refresh-userpd-bootargs.patch` | remoteproc: qcom: wcss: refresh UserPD bootargs on load |
| `2000-06-remoteproc-qcom-q6v5-distinguish-crash-completions.patch` | `3300-06-remoteproc-qcom-q6v5-distinguish-crash-completions.patch` | remoteproc: qcom: q6v5: distinguish crash completions |
| `2000-07-arm64-dts-qcom-ipq5018-add-nodes-to-bring-up-q6.patch` | `3300-07-arm64-dts-qcom-ipq5018-add-nodes-to-bring-up-q6.patch` | arm64: dts: qcom: ipq5018: add nodes to bring up q6 |
| `2000-08-arm64-dts-qcom-ipq5332-add-nodes-to-bring-up-q6.patch` | `3300-08-arm64-dts-qcom-ipq5332-add-nodes-to-bring-up-q6.patch` | arm64: dts: qcom: ipq5332: add nodes to bring up q6 |
| `2000-10-dt-bindings-clock-qcom-Add-CMN-PLL-support-for-IPQ53.patch` | `3300-10-dt-bindings-clock-qcom-Add-CMN-PLL-support-for-IPQ53.patch` | dt-bindings: clock: qcom: Add CMN PLL support for IPQ5332 SoC |
| `2000-11-clk-qcom-cmnpll-Add-IPQ5332-SoC-support.patch` | `3300-11-clk-qcom-cmnpll-Add-IPQ5332-SoC-support.patch` | clk: qcom: cmnpll: Add IPQ5332 SoC support |
| `2000-12-arm64-dts-ipq5332-Add-CMN-PLL-node-for-networking-ha.patch` | `3300-12-arm64-dts-ipq5332-Add-CMN-PLL-node-for-networking-ha.patch` | arm64: dts: ipq5332: Add CMN PLL node for networking hardware |
| `2000-13-arm64-dts-qcom-Represent-xo_board-as-fixed-factor-cl.patch` | `3300-13-arm64-dts-qcom-Represent-xo_board-as-fixed-factor-cl.patch` | arm64: dts: qcom: Represent xo_board as fixed-factor clock on IPQ5332 |
| `2000-14-arm64-dts-qcom-ipq5424-Add-QPIC-SPI-NAND-controller-.patch` | `3300-14-arm64-dts-qcom-ipq5424-Add-QPIC-SPI-NAND-controller-.patch` | arm64: dts: qcom: ipq5424: Add QPIC SPI NAND controller support |
| `2000-15-arm64-dts-qcom-ipq5332-Add-QPIC-SPI-NAND-controller-.patch` | `3300-15-arm64-dts-qcom-ipq5332-Add-QPIC-SPI-NAND-controller-.patch` | arm64: dts: qcom: ipq5332: Add QPIC SPI NAND controller support |
| `2000-16-arm64-dts-qcom-ipq5424-rdp466-Enable-QPIC-SPI-NAND-s.patch` | `3300-16-arm64-dts-qcom-ipq5424-rdp466-Enable-QPIC-SPI-NAND-s.patch` | arm64: dts: qcom: ipq5424-rdp466: Enable QPIC SPI NAND support |
| `2000-17-arm64-dts-qcom-pq5332-rdp-common-Enable-QPIC-SPI-NAN.patch` | `3300-17-arm64-dts-qcom-pq5332-rdp-common-Enable-QPIC-SPI-NAN.patch` | arm64: dts: qcom: pq5332-rdp-common: Enable QPIC SPI NAND support |
| `2000-18-arm64-dts-qcom-ipq5424-rdp466-Remove-eMMC-support.patch` | `3300-18-arm64-dts-qcom-ipq5424-rdp466-Remove-eMMC-support.patch` | arm64: dts: qcom: ipq5424-rdp466: Remove eMMC support |
| `2000-19-arm64-dts-qcom-ipq5332-rdp442-Remove-eMMC-support.patch` | `3300-19-arm64-dts-qcom-ipq5332-rdp442-Remove-eMMC-support.patch` | arm64: dts: qcom: ipq5332-rdp442: Remove eMMC support |
| `2000-20-arm64-dts-qcom-add-wifi-node-for-IPQ5332-based-RDP44.patch` | `3300-20-arm64-dts-qcom-add-wifi-node-for-IPQ5332-based-RDP44.patch` | arm64: dts: qcom: add wifi node for IPQ5332 based RDP441 |
| `2000-21-phy-qcom-add-ipq5332-usb3-uniphy.patch` | `3300-21-phy-qcom-add-ipq5332-usb3-uniphy.patch` | phy: qcom: add IPQ5332 USB3 22ULL UNIPHY |
| `2001-01-net-dsa-preserve-service-and-customer-VLAN-tags.patch` | `3301-01-net-dsa-preserve-service-and-customer-VLAN-tags.patch` | net: dsa: preserve service and customer VLAN tags |

## Refresh notes (rebase onto `ea42d87528`, 2026-12-05 PST)

Six patches failed and thirteen applied with fuzz on the new base. All now apply with 0 fuzz.

| Patch | Cause | Change | Judgement |
|---|---|---|---|
| `3231` ppe: track TX DMA mappings (was `0531`) | upstream `0370` (edma: wake the Tx queue of the completed ring) adds `queue_id` to the `edma_tx_complete()` declarations that `3231` rewrites | declaration hunk re-based: `u32 cons_idx, data, cpu_id, queue_id;`; `end_idx`, `more_bit`, `skb` removed as before. Upstream's `queue_id` wake logic is untouched and does not use `end_idx`. | context only |
| `3232` ppe: harden EDMA lifecycle (was `0532`) | upstream `0368` (edma: spread Rx ring interrupts over the cores) sets an affinity hint after each Rx `request_irq()` and clears it before each Rx `free_irq()`, in the two places `3232` restructures | the new single `err:` unwind (frees only the IRQs actually requested, in reverse) now calls `irq_update_affinity_hint(irq, NULL)` before each Rx ring `free_irq()`; `edma_destroy()` keeps upstream's hint clear and adds the fork's `irq_clear_status_flags()`, NULLing and `edma_hw_cleanup()`. Upstream's `irq_set_affinity_and_hint()` at request time is kept (it sits after the fork's `rx_irqs++`). | **yes, small**: required because `free_irq()` warns if a hint is still set. Who owns Rx IRQ affinity (kernel hint vs. the target's `40-smp-affinity` script or a downstream affinity script) is a separate open decision; this refresh keeps upstream's kernel hint. |
| `3235` ppe: reclaim TX descriptors on completion | none | unchanged; it keeps `avail_desc` an `atomic_t` (`atomic_inc` / `atomic_try_cmpxchg` / `atomic_add`), which the downstream firmware's `0547` relies on | none |
| ath12k `906-01` add native PPE Direct Switch | upstream reworded the `ATH12K_THERMAL` help text (and the old patch had space-indented context) | Kconfig hunk re-anchored; the added `ATH12K_PPE_DS_SUPPORT` symbol is unchanged | context only |
| ath12k `906-06` auto-enable Direct Switch | failed only because `906-01` failed | unchanged; applies on the refreshed `906-01` | none |
| hostapd `990-01` find BSSID across interfaces | upstream `922` replaced `get_hapd_bssid()` with `get_hapd_bssid_rx(iface, bssid, addr, link_id)` in `hostapd_rx_from_unknown_sta()` | first lookup uses the new call; the cross-interface search also uses `get_hapd_bssid_rx()` | **yes**: with plain `get_hapd_bssid()` the search could find the same AP MLD through another `hostapd_iface` and bypass `922`'s rule (no-link frame from an unknown sender on an AP MLD matches no BSS) |
| hostapd `990-04` same-band MLD reauthentication | upstream added ubus `connect_refused_notify()` before the FT and FILS finish replies | notify calls kept (they still report the station address); the fork's reply-destination selection (`auth_link_addr`) sits between notify and `send_auth_reply()` | small: order of a notify and a lookup, no behaviour change intended |
| fuzz only | context drift | `quilt refresh`, no code change: generic hack `768`, `769`; qualcommbe `3241`; ath12k `101-01`, `901-03`, `901-30`, `901-36`, `903-04`, `903-13`, `903-14`, `903-21`; hostapd `990-02` | none |

Still to re-test on hardware (behaviour, not apply): hostapd `990-03`/`990-04` against upstream MLD patches
`887`-`927` (`895`, `899`, `900` cover SA Query/OCI on MLD), DFS CAC with an MLO AP (`313-01`, `991-xx` vs upstream
`509`-`513`, `914`, `925`, `926`), WDS / AP_VLAN (`904-02`, `906-07`..`09` vs upstream `018`, `494`, `395`-`397`),
EDMA Tx stall and Rx IRQ placement.
