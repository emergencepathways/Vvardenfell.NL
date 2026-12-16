"""Syntax-check all Lua files under LuaJIT (OpenMW's Lua) and run pure-module tests. Run: python tests/test_lua.py"""
import glob, sys
from pathlib import Path
import lupa.luajit21 as luajit

ROOT = Path(__file__).resolve().parent.parent
lua = luajit.LuaRuntime(unpack_returned_tuples=True)
check = lua.eval("function(s, n) local f, e = loadstring(s, '@'..n); return f ~= nil, e end")
bad = 0
for f in sorted(glob.glob(str(ROOT / "scripts/**/*.lua"), recursive=True)):
    ok, err = check(Path(f).read_text(), f)
    rel = Path(f).relative_to(ROOT)
    print(("OK   " if ok else "FAIL ") + str(rel), "" if ok else err)
    bad += not ok

lua.execute(f"ROOT = [[{ROOT}]]")
print(lua.execute((ROOT / "tests/logic_tests.lua").read_text()))
sys.exit(1 if bad else 0)
