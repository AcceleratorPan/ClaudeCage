"""Run after lab.sh start. Only the test browser and display :99 are used."""
import runpy
import subprocess
import time
from pathlib import Path

from ws import CDP

pid = int(subprocess.check_output([Path(__file__).with_name("lab.sh"), "chrome-pid"]))
browser = CDP(9399)
browser.eval("t.value=''; log.length=0; t.focus()")
clip = ["xclip", "-display", ":99", "-selection", "clipboard"]
subprocess.run(clip + ["-in"], input=b"guest", check=True)
text = "Hello 中文 한글 日本語 🙂\nsecond line"
insert = runpy.run_path("/usr/local/bin/box-text")["insert"]
assert insert(pid, text.encode())
time.sleep(0.2)
assert browser.eval("t.value") == text
assert not browser.eval("log.some(e => e[0] === 'kd' && e[1] === 'Enter')")
assert subprocess.check_output(clip + ["-out"]) == b"guest"
print("Text inserted, desktop clipboard unchanged")
