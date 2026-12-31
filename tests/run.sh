#!/usr/bin/env bash
# Godot 테스트 실행: 앱 폴더에서  bash tests/run.sh
# 실행 파일: 환경변수 GODOT_BIN → 준엽님 Windows의 Godot 4.8(콘솔 버전) → PATH의 godot(Mac 등) 순서.
# 4.7.2로 돌아갈 때는 GODOT_BIN=godot
cd "$(dirname "$0")/.." || exit 1
win48="C:/Godot/4.8/Godot_v4.8-stable_win64_console.exe"
if [ -n "$GODOT_BIN" ]; then godot="$GODOT_BIN"; elif [ -x "$win48" ]; then godot="$win48"; else godot=godot; fi
if ! command -v "$godot" >/dev/null 2>&1; then
  echo "Godot 실행 파일을 찾지 못했습니다: $godot — Godot 4.8을 설치하거나 GODOT_BIN에 실행 파일 위치를 적어 주세요." >&2
  exit 1
fi
echo "Godot $("$godot" --version | tr -d '\r')"
limit=""; command -v timeout >/dev/null 2>&1 && limit="timeout 240"   # 데모 길이 테스트가 늘어 150에서 올림(2026-12-27). 멈춘 게임이 훅을 붙잡지 않게
# 새로 받은 폴더에는 .godot/(class_name 목록)이 없으므로 먼저 만든다
$limit "$godot" --headless --path . --import >/dev/null 2>&1 || { echo "Godot 가져오기(--import) 실패" >&2; exit 1; }
$limit "$godot" --headless --path . --scene res://tests/test_runner.tscn
