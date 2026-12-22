#!/bin/bash
set -euo pipefail
n=$(cat edit/frames)
ffmpeg -nostdin -y -hide_banner -loglevel info -progress edit/encode-progress.txt -nostats -threads 3 -f concat -safe 0 -i edit/src.ffconcat -f ffmetadata -i edit/chapters.ffmeta -filter_complex_threads 4 \
-filter_complex "[0:v]fps=30,trim=end_frame=$n,setsar=1,pad=1920:1080:0:0:color=0x03293c,ass=edit/marks.ass,split[raw][marked];[raw]scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[base];[marked]ass=edit/words.ass,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[captioned]" \
-map '[base]' -map_metadata 1 -map_chapters 1 -an -c:v libx264 -preset veryfast -threads 6 -crf 14 -g 90 -profile:v high -level:v 4.1 -color_primaries bt709 -color_trc bt709 -colorspace bt709 -movflags +faststart edit/master.mp4 \
-map '[captioned]' -map_metadata 1 -map_chapters 1 -an -c:v libx264 -preset veryfast -threads 6 -crf 14 -g 90 -profile:v high -level:v 4.1 -color_primaries bt709 -color_trc bt709 -colorspace bt709 -movflags +faststart edit/burn.mp4
set -eu
for kind in "voiceover master" "captioned";do
  if [[ "$kind" = captioned ]];then
    src=edit/burn.mp4
  else src=edit/master.mp4
  fi
  ffmpeg -nostdin -hide_banner -loglevel error -y -i "$src" -f ffmetadata -i edit/chapters.ffmeta -map 0:v:0 -c copy -map_metadata 1 -map_chapters 1 -bsf:v h264_metadata=colour_primaries=1:transfer_characteristics=1:matrix_coefficients=1 -color_primaries bt709 -color_trc bt709 -colorspace bt709 -movflags +faststart "edit/final-$kind.mp4"
  mv "edit/final-$kind.mp4" "deliver/TypeSec - $kind.mp4"
  ffmpeg -nostdin -hide_banner -i "deliver/TypeSec - $kind.mp4" -map 0:v -frames:v 1 -f null - 2>&1|grep -E 'Stream #|Duration:|Chapter #'|cut -c1-134
done
ls -lh deliver/*mp4
