cd /home/claude/work/carte; for f in b3 b4 b5 b6 pack voirie; do python3 $f.py > $f.log 2>&1 || { echo ECHEC $f; tail -5 $f.log; exit 1; }; done; tail -1 b6.log; grep Mo pack.log
