# play.sh <seconds> <fps> [extra args]: one off-screen match; frames to Saved/Screenshots
OUT=${OUT:-a}; P="$(cd "$(dirname "$0")" && pwd -W)/../RaananaRoyale"; [ -n "$RR_PROJ" ] && P="$RR_PROJ"; cd "$P"; S=$1; F=$2; shift 2
rm -f Saved/Screenshots/WindowsEditor/MovieFrame*.png
timeout 280 "$HOME/Epic Games/UE_5.9/Engine/Binaries/Win64/UnrealEditor-Cmd.exe" "$P/RaananaRoyale.uproject" -game -RenderOffscreen -windowed -ResX=960 -ResY=540 -benchmark -fps=$F -benchmarkseconds=$S -dumpmovie ${RR_MENU:--nomenu} -nosound -unattended -log=GameTest_$OUT.log "$@" > /dev/null 2>&1; echo exit $?
ls Saved/Screenshots/WindowsEditor 2>/dev/null | wc -l; ls Saved/Screenshots/WindowsEditor 2>/dev/null | tail -2
sed -n '/LoadMap:/,$p' Saved/Logs/GameTest_$OUT.log | grep -v "Empty bounds\|generator\|test\[\|LogEditorDataStorage\|LogStreaming" | grep -i "error\|warning\|LoadMap\|Raanana match\|Accessed None" | cut -c1-240 | sed 's/^\[[^]]*\]\[ *[0-9]*\]//' | sort | uniq -c | sort -rn | head -20
