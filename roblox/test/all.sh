#!/bin/bash
# test/all.sh [JOBS]: runs every test part in test/all.txt, JOBS (4) at once, about 2 minutes. Prints what fails, then how many passed.
# Run ./build.sh first. A new test needs a line in test/all.txt
cd "$(dirname "$0")/.." || exit 1
O=$(mktemp -d)
xargs -P"${1:-4}" -I{} sh -c 'set -- {}; n=$(echo "$*"|tr " " _); a=$1; shift; timeout 400 lune run test/$a "$@" >'$O'/$n.log 2>&1; c=$?; echo "$c $n | $(tail -1 '$O'/$n.log|cut -c1-140) | err $(grep -c "^ERROR\|WRONG" '$O'/$n.log)"' < test/all.txt > $O/sum
grep -v "^0.*err 0" $O/sum
echo "$(grep -c "^0.*err 0" $O/sum) of $(wc -l < test/all.txt) passed. Logs in $O"
