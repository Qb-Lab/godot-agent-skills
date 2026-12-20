"""Pins the cases of unreal-agent-skills' judge tests (skills/unreal-verify/tests/test_states.py)
for the GDScript judge of tools/anticrunch_states.gd: every run that test writes, with what
states.py made of it, into tests/states/judge-cases/<test>-<n>/. tests/states/judge.sh then judges
each with the GDScript judge and holds it to the same exit and ids (polished-mvp phase 14b).

    python tests/states/pin_cases.py <unreal-agent-skills folder>

Run it again when states.py or its tests change; judge.sh says when the pinned cases are older
than the checkout beside this repo. The runs are put in Godot's form as they are pinned: each
screen names its Control (`of`) and the project's Theme, the play-through ended, the master bus at the volume, and `actions`
stands for Enhanced Input's `enhanced`. What only one engine has (the source scans, the Theme,
the play-through) is left out of the comparison by judge.sh.
"""

import hashlib
import io
import json
import os
import shutil
import sys
import unittest
from contextlib import redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "judge-cases")


def godot_form(flow):
    for name, screen in (flow.get("screens") or {}).items():
        if isinstance(screen, dict):
            screen.setdefault("of", screen.get("widget", name))
            screen.setdefault("theme", "res://ui/theme.tres")
    flow["playthrough"] = True
    # Godot reads the audio buses with the settings: here the master bus follows the volume.
    for visit in flow.get("settings") or []:
        for side in ("entry", "exit"):
            shown = visit.get(side) if isinstance(visit, dict) else None
            if isinstance(shown, dict):
                volumes = [one.get("value") for one in shown.get("values", []) if isinstance(one, dict)
                           and "volume" in str(one.get("name", "")).lower()]
                shown.setdefault("buses", {"Master": volumes[0] if volumes else 1.0})
    for moment in (flow.get("input") or {}).values() if isinstance(flow.get("input"), dict) else []:
        if isinstance(moment, dict) and "enhanced" in moment:
            moment["actions"] = moment["enhanced"]
    return flow


def main(unreal):
    tests = os.path.join(unreal, "skills", "unreal-verify", "tests")
    sys.path.insert(0, tests)
    sys.path.insert(0, os.path.join(unreal, "skills", "unreal-verify", "scripts"))
    import states  # noqa: E402
    import test_states  # noqa: E402

    shutil.rmtree(OUT, ignore_errors=True)
    os.makedirs(OUT)
    current = {"name": "", "n": 0}
    judge = states.main

    def pinned(args):
        code = judge(args)
        if args[:1] == ["measure"] or len(args) != 1:
            return code
        root = args[0]
        final = os.path.join(root, ".anticrunch", "work", "final")
        report = os.path.join(final, "states.json")
        ids = None
        if code != 2 and os.path.exists(report):
            with open(report, encoding="utf-8") as handle:
                ids = sorted(one["id"] for one in json.load(handle)["findings"])
        current["n"] += 1
        case = os.path.join(OUT, "%s-%d" % (current["name"], current["n"]))
        for label in ("1080", "720"):
            run = os.path.join(final, "states", label)
            if not os.path.isdir(run):
                continue
            shutil.copytree(run, os.path.join(case, ".anticrunch", "work", "final", "states", label))
            path = os.path.join(case, ".anticrunch", "work", "final", "states", label, "flow.json")
            if os.path.exists(path):
                try:
                    with open(path, encoding="utf-8") as handle:
                        flow = json.load(handle)
                except ValueError:
                    continue
                if isinstance(flow, dict):
                    with open(path, "w", encoding="utf-8", newline="\n") as handle:
                        json.dump(godot_form(flow), handle, indent=1, sort_keys=True)
                        handle.write("\n")
        for kept in ("docs", os.path.join(".anticrunch", "contract")):
            if os.path.isdir(os.path.join(root, kept)):
                shutil.copytree(os.path.join(root, kept), os.path.join(case, kept))
        os.makedirs(case, exist_ok=True)
        with open(os.path.join(case, "expected.json"), "w", encoding="utf-8", newline="\n") as handle:
            json.dump({"exit": code, "ids": ids}, handle, indent=1)
            handle.write("\n")
        return code

    states.main = pinned
    run = test_states.States.judge

    def named(self):
        name = self.id().split(".")[-1].replace("test_", "")
        if current["name"] != name:
            current["name"], current["n"] = name, 0
        return run(self)

    test_states.States.judge = named
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(test_states.States)
    result = unittest.TextTestRunner(stream=io.StringIO()).run(suite)
    if not result.wasSuccessful():
        sys.exit("test_states.py did not pass in %s: pin nothing from it" % tests)
    # One rule the tests of states.py leave out: a screen counted and never read at all. Made from
    # the whole game, judged by states.py like the others.
    states.main = judge
    base = os.path.join(OUT, "passes_a_game_with_every_state_in_its_order-1")
    unread = os.path.join(OUT, "pinned_here_a_screen_never_read-1")
    shutil.copytree(base, unread)
    for label in ("1080", "720"):
        path = os.path.join(unread, ".anticrunch", "work", "final", "states", label, "flow.json")
        with open(path, encoding="utf-8") as handle:
            flow = json.load(handle)
        flow["screens"]["win"] = None
        with open(path, "w", encoding="utf-8", newline="\n") as handle:
            json.dump(flow, handle, indent=1, sort_keys=True)
            handle.write("\n")
    with redirect_stdout(io.StringIO()):
        code = judge([unread])
    report = os.path.join(unread, ".anticrunch", "work", "final", "states.json")
    with open(report, encoding="utf-8") as handle:
        ids = sorted(one["id"] for one in json.load(handle)["findings"])
    os.remove(report)
    with open(os.path.join(unread, "expected.json"), "w", encoding="utf-8", newline="\n") as handle:
        json.dump({"exit": code, "ids": ids}, handle, indent=1)
        handle.write("\n")
    digest = hashlib.sha1()
    for file in ("test_states.py",):
        with open(os.path.join(tests, file), "rb") as handle:
            digest.update(handle.read())
    with open(os.path.join(tests, "..", "scripts", "states.py"), "rb") as handle:
        digest.update(handle.read())
    with open(os.path.join(OUT, "PINNED"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(digest.hexdigest() + "\n")
    print("pinned %d runs of %d tests into %s" % (len(os.listdir(OUT)) - 1, suite.countTestCases(), OUT))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("python tests/states/pin_cases.py <unreal-agent-skills folder>")
    main(os.path.abspath(sys.argv[1]))
