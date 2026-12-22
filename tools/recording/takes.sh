# Film takes in order and stop at the first failure.
for x in "$@"; do perl -e 'alarm 100; exec @ARGV' node scripts/$x.cjs $x > $x.log 2>&1; r=$?; echo "== $x $r"; tail -4 $x.log | cut -c1-200; [ $r = 0 ] || exit 1; done
