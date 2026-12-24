#!/bin/bash
# The five YouTube Shorts. bash tools/shorts/make.sh film   films every clip in jobs.txt from the game's own code (about 90 s)
#                          bash tools/shorts/make.sh        draws, scores and joins the videos -> videos/out/short_*.mp4
# LUAU = the luau program, if it isn't on the PATH.
cd "$(dirname "$0")/../.."; T=tools/shorts; F=videos/film; O=videos/out; mkdir -p $F $O; export LUAU=${LUAU:-luau}
one() { # name 'lua job'
	python3 - "$1" "$2" <<'P'
import sys; sys.path.insert(0,'tools/shorts'); import bundle
bundle.bundle('scene("%s", function()\n' % sys.argv[1] + open('tools/shorts/film.luau').read().replace('--JOB', sys.argv[2]) + '\nend)\n', 'videos/film/%s_run.luau' % sys.argv[1])
P
	$LUAU --codegen -O2 videos/film/$1_run.luau > videos/film/$1.log 2>&1
	grep "^SHOT" videos/film/$1.log | cut -c6- > videos/film/$1.jsonl; grep "SCENE-FAIL" videos/film/$1.log | head -3
	rm videos/film/$1.log videos/film/$1_run.luau; echo "$1: $(wc -l < videos/film/$1.jsonl) frames"
}
export -f one
if [ "$1" = film ]; then
	python3 tests/build_duels.py > /dev/null
	tr '\n' '\0' < $T/${2:-jobs.txt} | xargs -0 -P4 -I{} bash -c 'l="$1"; one "${l%%|*}" "${l#*|}"' _ {}
	xz -dc $T/comeback.jsonl.xz > $F/c2.jsonl # Short 1's match: every new film of it goes another way, so this one is kept
	exit
fi
N=(x comeback which_ultimate who_are_you_maining 8_arenas tomorrow)
for v in 1 2 3 4 5; do for i in 0 1 2 3 4 5; do echo "$v $i"; done; done | xargs -P4 -L1 sh -c 'OMP_NUM_THREADS=1 python3 tools/shorts/shorts.py $0 videos/film/$0_$1.mp4 $1/6'
for v in 1 2 3 4 5; do
	python3 $T/shorts.py $v --sound $F/$v.wav
	for i in 0 1 2 3 4 5; do echo "file '${v}_$i.mp4'"; done > $F/$v.txt
	ffmpeg -y -v error -f concat -safe 0 -i $F/$v.txt -i $F/$v.wav -c:v copy -c:a aac -b:a 256k -movflags +faststart -shortest $O/short_${v}_${N[$v]}.mp4
done
