#!/bin/bash
mkdir -p out; cp ../../build.log out/ 2>/dev/null
APP="$PWD/../../build/Build/Products/Release/YM Player.app/Contents/MacOS/YM Player"
ffmpeg -v error -f lavfi -i "gradients=s=1280x720:r=15:d=60:c0=0x0d1c2b:c1=0x2d5a6e:c2=0xc88d4f:c3=0xf0c98a:n=4:speed=0.02" -f lavfi -i "sine=f=330:d=60" -c:v libx264 -preset ultrafast -b:v 900k -pix_fmt yuv420p -g 30 -c:a aac one.mp4
for i in $(seq 11); do echo "file one.mp4"; done > l.txt
ffmpeg -v error -f concat -i l.txt -c copy -movflags +faststart film.mp4; ffmpeg -v error -f concat -i l.txt -c copy -f mpegts live.ts
node server.mjs > server.log 2>&1 &
"$APP" & sleep 8; screencapture -x out/00-login.png; kill %2; sleep 1
defaults write com.apple.dock autohide -bool true; killall Dock; sleep 2
node seedmac.mjs > seed.sh; bash seed.sh
s() { n=$1; w=$2; shift 2; env "$@" "$APP" > app.log 2>&1 & p=$!; sleep $w; screencapture -x out/$n.png; echo "$n $(kill -0 $p 2>&1 && echo alive)"; }
k() { kill $p; sleep 1; }
s 01-home 20 A=1; k
s 02-live 16 YM_PAGE=live; k; s 03-movies 14 YM_PAGE=movies; k; s 04-series 14 YM_PAGE=series; k
s 05-search 16 YM_PAGE=search YM_QUERY=gold; k; s 06-downloads 6 YM_PAGE=downloads; k
s 07-settings 8 YM_PAGE=settings; k; s 08-settings-home 8 YM_PAGE=settings "YM_SET=Home Screen"; k; s 09-settings-subs 8 YM_PAGE=settings YM_SET=Subtitles; k
s 10-movie 17 YM_DETAIL=movie:5003; k; s 11-series 17 YM_DETAIL=series:8002; k; s 12-new-episode 17 YM_DETAIL=series:8003; k
s 13-player 13 YM_PLAY=movie:5003; k; L=$(node -e 'import("./fixtures.mjs").then(f=>console.log(f.live[2].stream_id))'); s 14-player-live 13 YM_PLAY=live:$L; k
s 15-near-end 12 YM_EP=8004; for n in 1 2 3 4 5 6; do sleep 2; screencapture -x out/16-near-$n.png; done; k
defaults write com.ymplayer.mac appearance -int 1
s 20-light-home 16 A=1; k; s 21-light-settings 8 YM_PAGE=settings; k; s 22-light-movie 16 YM_DETAIL=movie:5003; k; s 23-light-search 16 YM_PAGE=search YM_QUERY=gold; k
ls ~/Library/Logs/DiagnosticReports > out/crashes.txt; cp ~/Library/Logs/DiagnosticReports/YM* out/ 2>/dev/null; cp server.log app.log out/
cd out; for f in *.png; do ffmpeg -v error -y -i "$f" -vf "scale='min(1600,iw)':-2" -q:v 3 "${f%.png}.jpg" && rm "$f"; done; exit 0
