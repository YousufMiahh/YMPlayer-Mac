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
s 11-gangs 22 YM_DETAIL=series:8007; k
curl -s -o /dev/null -w 'tmdb %{http_code}\n' https://api.themoviedb.org/3/ > out/net.txt
ls ~/Library/Logs/DiagnosticReports > out/crashes.txt; cp ~/Library/Logs/DiagnosticReports/YM* out/ 2>/dev/null; cp server.log app.log out/
cd out; for f in *.png; do ffmpeg -v error -y -i "$f" -vf "scale='min(1600,iw)':-2" -q:v 3 "${f%.png}.jpg" && rm "$f"; done; exit 0
