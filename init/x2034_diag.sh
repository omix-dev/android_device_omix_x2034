#!/system/bin/sh
# Independent hang witness.  Rolling log in /tmp mirrored into `misc` scratch at
# 128K..248K; full dmesg mirrored at 288K..~500K; boot-stage marker lives at 256K.
# Recovery reads:
#   dd if=/dev/block/by-name/misc bs=1 skip=131072 count=120000 2>/dev/null | strings
#   dd if=/dev/block/by-name/misc bs=1 skip=294912 count=220000 2>/dev/null | strings

export PATH=/system/bin:/vendor/bin
export LC_ALL=C

LOG=/tmp/xdiag.txt
: > "$LOG"
MIRROR=/dev/block/by-name/misc
MOFF=131072
MMAX=120000
DOFF=294912

stack_of() {
    pid=$1
    echo "  $pid $(cat /proc/$pid/comm 2>/dev/null) st=$(grep -m1 '^State' /proc/$pid/status 2>/dev/null | cut -f2) wchan=$(cat /proc/$pid/wchan 2>/dev/null)"
    cat /proc/$pid/stack 2>/dev/null | sed 's/^/      /'
}

snapshot() {
    {
    echo "===== SNAP up=$(cat /proc/uptime) ====="
    echo "-- mounts (all) --"
    cat /proc/mounts 2>/dev/null
    echo "-- services --"
    getprop 2>/dev/null | grep -E "init\.svc\.(mobicore|tee-1-1|vendor\.keymint-trustonic|keystore2|vold|servicemanager)|init\.svc_debug_pid\.(mobicore|tee-1-1|keystore2)"
    echo "-- key pids (with kernel stack) --"
    for n in vold vdc mobicore tee-1-1 vendor.keymint-trustonic keystore2 apexd hwservicemanager; do
        for pid in $(pidof "$n" 2>/dev/null); do stack_of "$pid"; done
    done
    echo "-- D-state procs (name+wchan only) --"
    for p in /proc/[0-9]*; do
        pid=${p#/proc/}
        st=$(grep -m1 '^State' "$p/status" 2>/dev/null | awk '{print $2}')
        [ "$st" = "D" ] && echo "  $pid $(cat $p/comm 2>/dev/null) wchan=$(cat /proc/$pid/wchan 2>/dev/null)"
    done
    echo "-- dmesg tail --"
    dmesg 2>/dev/null | tail -25
    } >> "$LOG" 2>&1
}

mirror() {
    tail -c $MMAX "$LOG" > /tmp/xdiag.tail 2>/dev/null
    dd if=/tmp/xdiag.tail of="$MIRROR" bs=1 seek=$MOFF conv=notrunc 2>/dev/null
    if [ -w /metadata ]; then cp /tmp/xdiag.tail /metadata/x2034_diag.txt 2>/dev/null; fi
    persist_data
}

persist_data() {
    # Once /data is mounted, keep the full (untruncated) log, dmesg and logcat
    # there; recovery can mount /data read-only and read them.
    [ -d /data ] && [ -w /data ] || return 0
    mkdir -p /data/local/tmp/xdiag 2>/dev/null
    cp "$LOG" /data/local/tmp/xdiag/diag.txt 2>/dev/null
    dmesg > /data/local/tmp/xdiag/dmesg.txt 2>/dev/null
    logcat -d -v threadtime > /data/local/tmp/xdiag/logcat.txt 2>/dev/null
}

copy_dmesg() {
    dmesg 2>/dev/null | tail -c 220000 > /tmp/xdiag.dmesg
    dd if=/tmp/xdiag.dmesg of="$MIRROR" bs=1 seek=$DOFF conv=notrunc 2>/dev/null
    if [ -w /metadata ]; then cp /tmp/xdiag.dmesg /metadata/x2034_dmesg.txt 2>/dev/null; fi
}

i=0
while [ $i -lt 120 ]; do
    snapshot
    copy_dmesg
    mirror
    i=$((i + 1))
    sleep 1
done
