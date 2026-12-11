#!/bin/sh
# Запуск игры: ./run.sh   (проверка без окна: ./run.sh --headless -- --test-sim)
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec godot --path "$DIR" "$@"
