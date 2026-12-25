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
# SET=2: the five of Dec 26 to 30 (shorts2.py), filmed with: make.sh film jobs_2.txt
export P=shorts; N=(x short_1_comeback short_2_which_ultimate short_3_who_are_you_maining short_4_8_arenas short_5_tomorrow)
if [ "$SET" = 2 ]; then P=shorts2; N=(x dec26_whose_eyes dec27_before_after dec28_1_hp dec29_marlo dec30_who_wins); fi
# SET=3: the five that send people to the trailer (shorts3.py; needs tools/thumbnails.py 1 first), filmed with: make.sh film jobs_3.txt, jobs_4.txt
if [ "$SET" = 3 ]; then P=shorts3; N=(x tease_wait_this_is_roblox tease_which_hits_hardest tease_2_hp_left tease_who_wins_this tease_never_got_hit); fi
# SET=4: the PIXELCLASH_* Shorts (shorts4.py, kit4.py), filmed with: make.sh film jobs_3.txt, jobs_4.txt, jobs_5.txt
# (the real matches in them come out another way each time: unpack matches_3.tar.xz and matches_4.tar.xz into videos/film after)
if [ "$SET" = 4 ]; then
	O=$O/PIXELCLASH_SHORTS; mkdir -p $O; V=${ONLY:-$(python3 $T/shorts4.py list)}; export OMP_NUM_THREADS=1
	for v in $V; do for i in 0 1 2 3; do echo "$v $i"; done; echo "$v sound"; done | xargs -P4 -L1 sh -c 'if [ $1 = sound ]; then python3 tools/shorts/shorts4.py $0 --sound videos/film/s4_$0.wav; else python3 tools/shorts/shorts4.py $0 videos/film/s4_$0_$1.mp4 $1/4; fi'
	for v in $V; do
		for i in 0 1 2 3; do echo "file 's4_${v}_$i.mp4'"; done > $F/s4_$v.txt
		ffmpeg -y -v error -f concat -safe 0 -i $F/s4_$v.txt -i $F/s4_$v.wav -c:v copy -c:a aac -b:a 256k -movflags +faststart $O/PIXELCLASH_$v.mp4 && echo "$v done"
	done
	exit
fi
# SET=5: the EDIT_* videos (edits.py, phonk.py), filmed with: make.sh film jobs_3.txt to jobs_6.txt
if [ "$SET" = 5 ]; then
	O=$O/PIXELCLASH_EDITS; mkdir -p $O; V=${ONLY:-$(python3 $T/edits.py list)}; export OMP_NUM_THREADS=1
	for v in $V; do for i in 0 1 2 3; do echo "$v $i"; done; echo "$v sound"; done | xargs -P${JOBS:-4} -L1 sh -c 'if [ $1 = sound ]; then python3 tools/shorts/edits.py $0 --sound videos/film/s5_$0.wav; else python3 tools/shorts/edits.py $0 videos/film/s5_$0_$1.mp4 $1/4; fi'
	for v in $V; do
		for i in 0 1 2 3; do echo "file 's5_${v}_$i.mp4'"; done > $F/s5_$v.txt
		ffmpeg -y -v error -f concat -safe 0 -i $F/s5_$v.txt -i $F/s5_$v.wav -c:v copy -c:a aac -b:a 256k -movflags +faststart $O/PIXELCLASH_$v.mp4 && echo "$v done"
	done
	exit
fi
V=${ONLY:-1 2 3 4 5}
for v in $V; do for i in 0 1 2 3 4 5; do echo "$v $i"; done; echo "$v sound"; done | OMP_NUM_THREADS=1 xargs -P4 -L1 sh -c 'if [ $1 = sound ]; then python3 tools/shorts/$P.py $0 --sound videos/film/$P$0.wav; else python3 tools/shorts/$P.py $0 videos/film/$P$0_$1.mp4 $1/6; fi'
for v in $V; do
	for i in 0 1 2 3 4 5; do echo "file '$P${v}_$i.mp4'"; done > $F/$v.txt
	ffmpeg -y -v error -f concat -safe 0 -i $F/$v.txt -i $F/$P$v.wav -c:v copy -c:a aac -b:a 256k -movflags +faststart -shortest $O/${N[$v]}.mp4
done
