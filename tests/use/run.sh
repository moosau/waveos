#!/bin/bash
# Uses every app and the shell as a person does (run.py), in the VM, with WaveOS installed as
# for the release (scripts/release.sh runs it): fails if a task fails or a program dies.
# Tasks "in part" and "skipped" do not fail it; what they leave for the eye is in their notes.
# With the account's password in WAVEOS_VM_PASSWORD, which the lock screen's and Passwords'
# tasks type.
#
#   tests/use/run.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
# Tasks left out of a release's run, by name, each with why:
#   others.open  every program that is not WaveOS's own: LibreOffice's do not always close
#                within a minute in a slow VM, a different one each time. Run it by hand.
left_out="others.open"

cd "$here/../.." || exit 2
python -X utf8 tests/use/test_run.py || exit 1
names=()
while read -r name; do
    name=${name%$'\r'}
    [[ " $left_out " == *" $name "* ]] || names+=("$name")
done < <(python -X utf8 tests/use/run.py --list)
[ "${#names[@]}" -gt 0 ] || { echo "run.py named no tasks" >&2; exit 2; }
echo "left out: $left_out"
exec python -X utf8 tests/use/run.py "${names[@]}"
