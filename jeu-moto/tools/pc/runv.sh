cd /home/claude/work; for k in $1; do timeout 1500 python3 veh.py $k 2>&1 | tail -7 | cut -c1-240; python3 lod.py $k 2>&1 | cut -c1-240; done > $2 2>&1; echo FINI >> $2
