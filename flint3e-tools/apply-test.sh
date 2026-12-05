#!/bin/bash
# Flint 3e apply test: apply every kernel, mac80211 (backports) and hostapd patch of an
# OpenWrt tree to pristine sources in OpenWrt order with GNU patch, and report fails,
# fuzz and "previously applied" hits. A rebase is accepted only with 0 FAIL and 0 FUZZ.
#
# Usage: apply-test.sh OPENWRT_TREE PRISTINE_DIR WORK_DIR [kernel|mac80211|hostapd|all]
#   PRISTINE_DIR holds unpacked linux-<ver>/, backports-<ver>/ and hostap-git/ (the
#   sources named by target/linux/generic/kernel-6.18, package/kernel/mac80211/Makefile
#   and package/network/services/hostapd/Makefile, hashes checked by the caller).
#   PATCH defaults to "patch"; use the same GNU patch as OpenWrt's tools/patch (2.8.1).
# Run on a case-sensitive Linux filesystem (a container volume, not a macOS mount).
set -uo pipefail
TREE=${1:?openwrt tree}
PRISTINE=${2:?pristine dir}
WORK=${3:?work dir}
WHAT=${4:-all}
PATCH=${PATCH:-patch}
export LC_ALL=C
KVER=6.18
KFULL=$KVER$(sed -n "s/^LINUX_VERSION-$KVER = //p" "$TREE/target/linux/generic/kernel-$KVER")
BPVER=$(sed -n 's/^PKG_SOURCE_VERSION:=//p' "$TREE/package/kernel/mac80211/Makefile")
fails=0 fuzz=0 dup=0

# apply_dir TARGET DIR LABEL KIND: like scripts/patch-kernel.sh (patch -f -p1, glob order, LC_ALL=C)
apply_dir() {
	local target=$1 dir=$2 label=$3 p out
	[ -d "$dir" ] || return 0
	for p in "$dir"/*; do
		[ -f "$p" ] || continue
		out=$("$PATCH" -f -p1 --no-backup-if-mismatch -d "$target" <"$p" 2>&1)
		if [ $? != 0 ]; then
			echo "FAIL $label/${p##*/}"
			echo "$out" | grep -E 'FAILED|Reversed|can.t find' | sed 's/^/    /'
			fails=$((fails + 1))
		fi
		if grep -q 'with fuzz' <<<"$out"; then
			echo "FUZZ $label/${p##*/}: $(grep -c 'with fuzz' <<<"$out") hunk(s)"
			fuzz=$((fuzz + 1))
		fi
		if grep -qiE 'previously applied|Reversed \(or previously applied\)' <<<"$out"; then
			echo "DUP  $label/${p##*/}"
			dup=$((dup + 1))
		fi
		echo "$label/${p##*/}" >>"$WORK/applied.$4"
	done
}

kernel() {
	local L=$WORK/linux t=$TREE/target/linux
	rm -rf "$L" "$WORK/applied.kernel"
	cp -a "$PRISTINE/linux-$KFULL" "$L"
	for d in "$t/generic/files" "$t/generic/files-$KVER" "$t/qualcommbe/files" "$t/qualcommbe/files-$KVER"; do
		[ -d "$d" ] && cp -R "$d/." "$L/"
	done
	local n0=$fails
	apply_dir "$L" "$t/generic/backport-$KVER" generic-backport kernel
	apply_dir "$L" "$t/generic/pending-$KVER" generic kernel
	apply_dir "$L" "$t/generic/hack-$KVER" generic-hack kernel
	apply_dir "$L" "$t/qualcommbe/patches-$KVER" platform kernel
	echo "kernel $KFULL: $(wc -l <"$WORK/applied.kernel") patches, $((fails - n0)) fail"
}

mac80211() {
	local B=$WORK/backports-$BPVER P=$TREE/package/kernel/mac80211/patches d
	rm -rf "$B" "$WORK/applied.mac80211"
	cp -a "$PRISTINE/backports-$BPVER" "$B"
	local n0=$fails
	# order of Build/Patch in package/kernel/mac80211/Makefile
	for d in build subsys ath ath5k ath9k ath10k ath11k ath12k rt2x00 mt7601u mwl brcm rtl; do
		apply_dir "$B" "$P/$d" "$d" mac80211
	done
	echo "mac80211 backports-$BPVER: $(wc -l <"$WORK/applied.mac80211") patches, $((fails - n0)) fail"
}

hostapd() {
	local H=$WORK/hostapd T=$TREE/package/network/services/hostapd
	rm -rf "$H" "$WORK/applied.hostapd"
	cp -a "$PRISTINE/hostap-git" "$H"
	cp -R "$T/src/." "$H/"
	local n0=$fails
	apply_dir "$H" "$T/patches" hostapd hostapd
	echo "hostapd: $(wc -l <"$WORK/applied.hostapd") patches, $((fails - n0)) fail"
}

mkdir -p "$WORK"
case $WHAT in
kernel | mac80211 | hostapd) $WHAT ;;
all) kernel; mac80211; hostapd ;;
*) echo "unknown: $WHAT" >&2; exit 2 ;;
esac
echo "TOTAL fail=$fails fuzz=$fuzz dup=$dup"
[ "$fails" = 0 ] && [ "$fuzz" = 0 ] && [ "$dup" = 0 ]
