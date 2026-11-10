#!/bin/bash
# Lane c4: every Code screen from the fixture, in Paper and Night, English and Arabic, then contact sheets of four.
# Usage: matrix.sh [variant ...]   variants: en-light en-dark ar-light ar-dark (default: all four)
#        SCREENS="01-list 02-card-removal" matrix.sh en-dark   (a subset)
set -u
SHOT=/Users/hatim/Desktop/ferry/docs/lanes/c4/shot.sh
OUT=/Users/hatim/Desktop/ferry/build/code-c4/shots
SHEETS=/Users/hatim/Desktop/ferry/build/code-c4/sheets
mkdir -p "$SHEETS"
# name | fixture switches (shot.sh KEY=value) | seconds to wait
LIST='01-list||3
02-card-removal|OPEN=ask-rm|3.5
03-card-question|OPEN=ask-q|3.5
04-card-plan|OPEN=ask-plan|3.5
05-card-edit|OPEN=ask-edit|3.5
06-answered-on-mac|OPEN=ask-rm WITHDRAW=1.5|3.2
07-session|SESSION=s-tests|4
08-session-queued|SESSION=s-tests COMPOSER=queued|4
09-session-iterm|SESSION=s-sketch|4
10-new|NEW=new|4
11-folders|NEW=folders|4.5
12-resume|NEW=resume|4.5
13-trust|NEW=trust|5
14-banner-pad|MODE=pad ARRIVE=1.5|3.4
15-settings|SETTINGS=settings MODE=pad|10
16-bottom-bar|SETTINGS=bar MODE=pad|10
17-more|SETTINGS=more MODE=pad|5
18-off-for-phone|GRANT=none|3
19-answer-only-card|GRANT=answer OPEN=ask-plan|3.5
20-session-failed-reply|SESSION=s-tests COMPOSER=failed|4
21-settings-claude-code|SETTINGS=code MODE=pad|10'
variants="${*:-en-light en-dark ar-light ar-dark}"
for v in $variants; do
    lang="${v%-*}"; app="${v#*-}"
    names=()
    while IFS='|' read -r name sw wait; do
        if [ -n "${SCREENS:-}" ] && [[ " $SCREENS " != *" $name "* ]]; then continue; fi
        # shellcheck disable=SC2086
        "$SHOT" "$name-$v" lang="$lang" appearance="$app" wait="$wait" $sw > /dev/null
        names+=("$OUT/$name-$v.png")
    done <<< "$LIST"
    i=0
    while [ $i -lt ${#names[@]} ]; do
        magick montage "${names[@]:$i:4}" -tile 4x1 -geometry 300x652+6+6 -background '#888888' "$SHEETS/$v-$((i / 4 + 1)).png"
        i=$((i + 4))
    done
    echo "$v: ${#names[@]} shots"
done
xcrun simctl terminate 0D2AF19A-F817-4291-A412-58FBC04C1EA7 com.hatim.ferry 2>/dev/null
xcrun simctl ui 0D2AF19A-F817-4291-A412-58FBC04C1EA7 appearance light
