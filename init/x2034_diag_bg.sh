#!/system/bin/sh
# Background the hang witness and return immediately, so init's blocking `exec`
# (e.g. `vdc checkpoint prepareCheckpoint`) does not prevent it from running.
/system/bin/sh /vendor/bin/x2034_diag.sh >/dev/null 2>&1 &
exit 0
