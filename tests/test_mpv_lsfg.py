"""mpv-lsfg with stand-ins for ffprobe, yt-dlp, gamescope and mpv.

Nothing is played. The last test uses the real mpv, if it is installed, to check
that its yt-dlp request matches the one the launcher saved.
"""

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LAUNCHER = ROOT / "bin/mpv-lsfg"

FFPROBE = """#!/bin/sh
case "$*" in
  *format_name*) printf 'index=0\\navg_frame_rate=%s\\nr_frame_rate=%s\\nformat_name=%s\\n' "$RATE" "$RATE" "${FORMAT:-matroska}" ;;
  *) printf 'codec_type=video\\navg_frame_rate=%s\\nr_frame_rate=%s\\n' "$RATE" "$RATE" ;;
esac
"""
YTDLP = """#!/bin/sh
echo call >>"$HOME/yt-dlp.calls"
cat "$HOME/answer.json"
"""
GAMESCOPE = """#!/bin/sh
printf '%s\\n' "$@" >"$HOME/gamescope.args"
while [ "$1" != -- ]; do shift; done
shift
"$@"
code=$?
[ -z "$ABORT" ] || exit 134
exit "$code"
"""
MPV = """#!/bin/sh
printf '%s\\n' "$@" >"$HOME/mpv.args"
exit "${MPV_EXIT:-0}"
"""


class Base(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        for name, text in {"ffprobe": FFPROBE, "yt-dlp": YTDLP, "gamescope": GAMESCOPE,
                           "mpv": MPV, "dll-check": "#!/bin/sh\necho $DLL\n[ -z \"$DLL\" ]\n"}.items():
            self.put(f"bin/{name}", text).chmod(0o755)
        self.put("layer.json", "{}")
        self.put("lsfg.toml", "version = 2\n")
        self.put("run/.keep", "")
        self.put("power/AC/type", "Mains\n")
        self.put("power/AC/online", "1\n")
        self.put("power/BAT/type", "Battery\n")
        self.put(".config/mpv/mpv.conf", (ROOT / "config/mpv.conf").read_text())
        self.video = self.put("a film.mkv", "")
        self.env = {
            "HOME": str(self.home), "PATH": f"{self.home}/bin:/usr/bin:/bin",
            "XDG_RUNTIME_DIR": str(self.home / "run"), "RATE": "24000/1001",
            "MPV_LSFG_REAL_MPV": str(self.home / "bin/mpv"),
            "MPV_LSFG_REAL_YTDLP": str(self.home / "bin/yt-dlp"),
            "MPV_LSFG_CONFIG": str(self.home / "lsfg.toml"),
            "MPV_LSFG_LAYER": str(self.home / "layer.json"),
            "MPV_LSFG_DLL_CHECK": str(self.home / "bin/dll-check"),
            "MPV_LSFG_POWER_SUPPLY_DIR": str(self.home / "power"),
        }

    def put(self, name, text):
        path = self.home / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path

    def run_it(self, *args, **env):
        return subprocess.run([str(LAUNCHER), *map(str, args)], env={**self.env, **env},
                              capture_output=True, text=True, timeout=30)

    def plan(self, *args, **env):
        result = self.run_it("--lsfg-dry-run", *args, **env)
        self.assertEqual(result.returncode, 0, result.stderr)
        return dict(line.split("=", 1) for line in result.stdout.splitlines())

    def args_of(self, program):
        return (self.home / f"{program}.args").read_text().splitlines()

    def leftovers(self):
        return [p.name for p in (self.home / "run").iterdir() if p.name != ".keep"]


class Decisions(Base):
    def test_rates_get_an_exact_multiple(self):
        for rate, profile, refresh in (("24000/1001", "lsvkmpv24", "96"), ("25/1", "lsvkmpv25", "100"),
                                       ("30/1", "lsvkmpv30", "120"), ("50/1", "lsvkmpv50", "100"),
                                       ("60000/1001", "lsvkmpv60", "120")):
            plan = self.plan(self.video, RATE=rate)
            self.assertEqual((plan["mode"], plan["profile"], plan["refresh"]), ("gamescope", profile, refresh))

    def test_other_rates_play_plain(self):
        for rate in ("15/1", "48/1", "72/1", "144/1"):
            self.assertEqual(self.plan(self.video, RATE=rate)["reason"], "profile-off")

    def test_reasons_to_play_plain(self):
        self.assertEqual(self.plan(self.video, MPV_LSFG="off")["reason"], "off")
        self.assertEqual(self.plan(self.video, DLL="dll-missing: x")["reason"], "dll-missing: x")
        self.assertEqual(self.plan(self.video, MPV_LSFG_LAYER="/none")["reason"], "missing-layer")
        self.assertEqual(self.plan(self.video, MPV_LSFG_CONFIG="/none")["reason"], "missing-config")
        self.assertEqual(self.plan(self.video, FORMAT="png_pipe")["reason"], "no-video-stream")
        self.assertEqual(self.plan("--no-video", self.video)["reason"], "no-video")
        self.assertEqual(self.plan("av://v4l2:/dev/video0")["reason"], "device")
        self.assertEqual(self.plan()["reason"], "no-media")

    def test_unknown_rate_is_not_guessed_unless_forced(self):
        self.assertEqual(self.plan(self.video, RATE="0/0")["reason"], "probe-failed")
        self.assertEqual(self.plan(self.video, RATE="0/0", MPV_LSFG="on")["fps"], "30")

    def test_battery(self):
        self.put("power/AC/online", "0\n")
        plan = self.plan(self.video)
        self.assertEqual((plan["reason"], plan["shaders"]), ("battery", "off"))
        self.assertEqual(self.plan(self.video, MPV_LSFG_ON_BATTERY="1")["mode"], "gamescope")

    def test_no_battery_counts_as_plugged_in(self):
        shutil.rmtree(self.home / "power")
        self.assertEqual(self.plan(self.video)["mode"], "gamescope")

    def test_folder_uses_its_first_video(self):
        folder = self.home / "season"
        self.put("season/notes.txt", "")
        self.assertEqual(self.plan(folder)["reason"], "directory")
        self.put("season/e01.mkv", "")
        self.assertEqual(self.plan(folder, RATE="25/1")["profile"], "lsvkmpv25")

    def test_values_of_options_are_not_the_media(self):
        plan = self.plan("--sub-file", "x.srt", "--start", "10", self.video)
        self.assertEqual(plan["target"], str(self.video))


class Playback(Base):
    def test_gamescope_command(self):
        self.put(".config/mpv-lsfg/config.env", "MPV_LSFG_GPU=1234:5678\nMPV_LSFG_WIDTH=2560\nMPV_LSFG_HEIGHT=1440\n")
        result = self.run_it("--volume=50", self.video)
        self.assertEqual(result.returncode, 0, result.stderr)
        args = self.args_of("gamescope")
        for option, value in (("-W", "2560"), ("-H", "1440"), ("-r", "96"), ("--prefer-vk-device", "1234:5678")):
            self.assertEqual(args[args.index(option) + 1], value)
        played = self.args_of("mpv")
        self.assertIn("--display-fps-override=96", played)
        self.assertEqual(played[-2:], ["--volume=50", str(self.video)])
        self.assertEqual(self.leftovers(), [])

    def test_abort_after_a_clean_exit_is_hidden(self):
        self.assertEqual(self.run_it(self.video, ABORT="1").returncode, 0)
        self.assertEqual(self.run_it(self.video, ABORT="1", MPV_EXIT="4").returncode, 0)

    def test_real_errors_are_not_hidden(self):
        self.assertEqual(self.run_it(self.video, ABORT="1", MPV_EXIT="2").returncode, 2)
        self.assertEqual(self.run_it(self.video, MPV_EXIT="3").returncode, 3)

    def test_plain_settings(self):
        self.put(".config/mpv-lsfg/config.env", "MPV_LSFG_PLAIN_HWDEC=vaapi\nMPV_LSFG_PLAIN_SHADERS=/x.glsl\n")
        self.run_it(self.video, MPV_LSFG="off")
        self.assertEqual(self.args_of("mpv"),
                         ["--hwdec=vaapi", "--glsl-shaders=", "--glsl-shader=/x.glsl", str(self.video)])
        self.run_it("--hwdec=no", self.video, MPV_LSFG="off")
        self.assertNotIn("--hwdec=vaapi", self.args_of("mpv"))


class YtDlp(Base):
    URL = "https://video.example/watch?v=1"

    def setUp(self):
        super().setUp()
        self.put("answer.json", json.dumps({
            "id": "1", "title": "t", "fps": 25, "vcodec": "vp9", "extractor": "example",
            "url": "https://video.example/1.mp4", "webpage_url": self.URL}))

    def calls(self):
        return len((self.home / "yt-dlp.calls").read_text().splitlines())

    def test_the_saved_answer_is_used_once(self):
        # Stand in for mpv: ask yt-dlp the same question twice through the shim.
        self.put("bin/mpv", f"""#!/bin/bash
for a; do case $a in *ytdl_hook-ytdl_path=*) shim=${{a#*ytdl_path=}}; shim=${{shim%%:*}} ;; esac; done
ask() {{ "$shim" --no-warnings -J --flat-playlist --sub-format ass/srt/best \\
  --format 'bv*[height<=?1080]+ba/b[height<=?1080]/b' --write-auto-sub --sub-langs 'en.*,-live_chat' \\
  --format-sort lang,quality,res,fps,hdr:12,vcodec:vp9.2 --write-srt --no-playlist -- "$1" >>"$HOME/heard"; }}
ask '{self.URL}'; ask '{self.URL}'
""").chmod(0o755)
        result = self.run_it(self.URL)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / "heard").read_text().count('"title"'), 2)
        self.assertEqual(self.calls(), 2)  # the probe, then the second question
        self.assertEqual(self.leftovers(), [])

    @unittest.skipUnless(os.access("/usr/bin/mpv", os.X_OK), "mpv is not installed")
    def test_real_mpv_asks_the_same_question(self):
        answer = json.loads((self.home / "answer.json").read_text())
        answer["url"] = "http://127.0.0.1:9/1.mp4"  # refused at once; only the question matters
        self.put("answer.json", json.dumps(answer))
        for conf in ((ROOT / "config/mpv.conf").read_text(), ""):
            self.put(".config/mpv/mpv.conf", conf)
            (self.home / "yt-dlp.calls").unlink(missing_ok=True)
            self.run_it("--vo=null", "--ao=null", "--idle=no", self.URL,
                        MPV_LSFG="auto", MPV_LSFG_REAL_MPV="/usr/bin/mpv")
            self.assertEqual(self.calls(), 1)


if __name__ == "__main__":
    unittest.main()
