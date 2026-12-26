#!/bin/sh
# Прогін гри ботами без Roblox Studio. Потрібен lune (https://github.com/lune-org/lune)
# tests/run.sh [перше зерно] [скільки]
L=${LUNE:-lune}; A=${1:-1}; N=${2:-20}
{
	for s in $(seq $A $((A + N - 1))); do echo "$s $((s % 6 + 1)) god server"; done   # чи прохідна кожна карта
	for s in $(seq $A $((A + N / 4))); do echo "$s $((s % 6 + 1)) normal"; done        # звичайна гра + клієнт зі скрімерами
	for s in $(seq $A $((A + N / 5))); do echo "$s 1 passive server"; done             # нерухомий гравець програє
} | xargs -P4 -L1 sh -c "timeout 170 $L run tests/play \"\$@\" 2>&1 | head -12" _
