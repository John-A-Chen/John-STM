"""Desk cube UI tester.

Builds the cube's screens on this computer and runs them on a pretend cube in the browser.

    python serve.py              test a copy, so the project's own files stay as they are
    python serve.py --project    work on the project's own files in firmware/app
    python serve.py --port 8480

It needs Python 3.9 or newer and a C compiler:
    Windows   the Visual Studio C++ build tools, and CMake (STM32CubeIDE comes with one)
    Linux     sudo apt install build-essential cmake ninja-build
    macOS     xcode-select --install, then brew install cmake ninja

It only answers this computer. Code you add runs with your own permissions, so only build code you trust.
"""
import argparse, hashlib, json, os, re, secrets, shutil, struct, subprocess, sys, threading, time, urllib.request, webbrowser, zipfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
APP = ROOT / "app"
LVGL = ROOT / "packages" / "lvgl"
LVGL_URL = "https://github.com/lvgl/lvgl/archive/refs/tags/v9.6.1.zip"
LVGL_SHA256 = "9dcb43a02ff682832a045ed1560407256a58a8cc803dae4241da5fbecefb43fc"
WINDOWS = os.name == "nt"
NAME = re.compile(r"^[A-Za-z0-9_][A-Za-z0-9_-]*\.[ch]$")
PARTS = ("touch", "motion", "battery", "vibration", "clock")
BIG = 60_000                            # files over this are pictures and fonts, so they aren't shown in the editor
LIMIT = 8_000_000


class Events:
    """Messages for the page. Each open page reads them from its own place in the list."""

    def __init__(self):
        self.items, self.first, self.news = [], 0, threading.Condition()

    def add(self, kind, data):
        with self.news:
            self.items.append((kind, data))
            if len(self.items) > 2000:
                del self.items[:1000]
                self.first += 1000
            self.news.notify_all()

    def after(self, place, wait):
        with self.news:
            if place >= self.first + len(self.items):
                self.news.wait(wait)
            start = max(place - self.first, 0)
            return self.items[start:], self.first + len(self.items)


events = Events()


class Cube:
    """The running program."""

    def __init__(self):
        self.process = None
        self.frame, self.number, self.changed = b"", 0, threading.Condition()
        self.lock = threading.Lock()
        self.heard, self.stuck = 0, False
        self.setup = {"battery": 76, "dock": 0, "face": 0, "speed": 1}
        self.missing = []
        threading.Thread(target=self._watch, daemon=True).start()

    def start(self, program):
        self.stop()
        words = [str(program)] + (["--missing", ",".join(self.missing)] if self.missing else [])
        extra = {"creationflags": subprocess.CREATE_NO_WINDOW} if WINDOWS else {}
        p = subprocess.Popen(words, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, cwd=program.parent, **extra)
        self.process, self.heard, self.stuck = p, time.time(), False
        threading.Thread(target=self._pictures, args=(p,), daemon=True).start()
        threading.Thread(target=self._printed, args=(p,), daemon=True).start()
        t = time.localtime()
        self.send([f"clock {t.tm_year} {t.tm_mon} {t.tm_mday} {t.tm_hour} {t.tm_min} {t.tm_sec}"]
                  + [f"{k} {v}" for k, v in self.setup.items()])
        events.add("run", {"running": True})

    def stop(self):
        p, self.process = self.process, None
        if p:
            p.kill()
            p.wait()

    def send(self, lines):
        for line in lines:
            word, _, value = line.partition(" ")
            if word in self.setup and value.isdigit():
                self.setup[word] = int(value)
        with self.lock:
            try:
                if self.process:
                    self.process.stdin.write("".join(f"{x}\n" for x in lines).encode())
                    self.process.stdin.flush()
            except OSError:
                pass

    def _pictures(self, p):
        read = p.stdout.read
        while True:
            head = read(5)
            if len(head) < 5:
                break
            kind, size = head[:1], struct.unpack("<I", head[1:])[0]
            data = read(size)
            self.heard, self.stuck = time.time(), False
            if kind == b"F":
                with self.changed:
                    self.frame, self.number = data, self.number + 1
                    self.changed.notify_all()
            elif kind in (b"S", b"I"):
                try:
                    events.add("state" if kind == b"S" else "look", json.loads(data.decode("utf-8", "replace")))
                except ValueError:
                    pass
        code = p.wait()
        if p is self.process:           # it ended without being asked to
            self.process = None
            why = {0xC0000005: "It used memory that isn't there. Look for an object or pointer that was never created.",
                   0xC00000FD: "It ran out of stack. A function may be calling itself without stopping.",
                   0xC0000094: "It divided by zero.", 0xC0000409: "It wrote past the end of an array.",
                   -11: "It used memory that isn't there. Look for an object or pointer that was never created.",
                   -8: "It divided by zero.", -6: "It stopped itself. Check the messages above."}
            events.add("run", {"running": False, "why": why.get(code if code < 0 else code & 0xFFFFFFFF, f"It ended with code {code}.")})

    def _printed(self, p):
        for line in iter(p.stderr.readline, b""):
            text = line.decode("utf-8", "replace").rstrip()
            if text:
                events.add("log", text[:400])

    def _watch(self):
        while True:
            time.sleep(1)
            if self.process and not self.stuck and time.time() - self.heard > 4:
                self.stuck = True
                events.add("run", {"running": True, "stuck": True})


class Builder:
    ERROR = re.compile(r"^(?P<file>.+?)[(:](?P<line>\d+)(?:[,:]\d+)?\)?\s*:\s*(?:fatal )?(?P<kind>error|warning)\b[ :]*(?P<text>.*)$")

    def __init__(self, work, cube):
        self.work, self.cube = work, cube
        self.out = ROOT / "build" / ("sim" if WINDOWS else "tester-" + sys.platform)
        self.run = ROOT / "build" / "tester" / "run"
        self.lock, self.env, self.count, self.program = threading.Lock(), None, 0, None
        self.last = None

    def _tools(self):
        """The environment with CMake, Ninja and a compiler in it."""
        env = dict(os.environ)
        if not WINDOWS:
            if not shutil.which("cmake"):
                raise RuntimeError("CMake isn't installed. See the top of serve.py for the command.")
            return env
        where = Path(os.environ.get("ProgramFiles(x86)", "C:/Program Files (x86)")) / "Microsoft Visual Studio/Installer/vswhere.exe"
        vs = where.exists() and subprocess.run([where, "-latest", "-products", "*", "-property", "installationPath"], capture_output=True, text=True).stdout.strip()
        if not vs:
            raise RuntimeError("This needs the Visual Studio C++ build tools. Install them, then press Build again.")
        shown = subprocess.run(f'"{vs}\\VC\\Auxiliary\\Build\\vcvars64.bat" >nul && set', shell=True, capture_output=True, text=True).stdout
        for line in shown.splitlines():
            key, _, value = line.partition("=")
            if key.upper() in ("PATH", "INCLUDE", "LIB", "LIBPATH"):
                env[key.upper() if key.upper() != "PATH" else "PATH"] = value
        env.pop("Path", None)
        env["VSLANG"] = "1033"          # messages in English, so the page can read them
        extra = []
        for ide in sorted(Path("C:/ST").glob("STM32CubeIDE_*"), reverse=True):
            for tool in ("cmake.win32", "ninja.win32"):
                extra += [str(p) for p in (ide / "STM32CubeIDE/plugins").glob(f"com.st.stm32cube.ide.mcu.externaltools.{tool}*/tools/bin")]
        extra += [f"{vs}\\Common7\\IDE\\CommonExtensions\\Microsoft\\CMake\\CMake\\bin", f"{vs}\\Common7\\IDE\\CommonExtensions\\Microsoft\\CMake\\Ninja"]
        env["PATH"] = os.pathsep.join([env.get("PATH", "")] + extra)
        if not shutil.which("cmake", path=env["PATH"]):
            raise RuntimeError("CMake wasn't found. Install it, or STM32CubeIDE, which comes with it.")
        return env

    def _ready(self):
        """True if the build folder is already set up for these files. Ninja notices new ones by itself."""
        cache = self.out / "CMakeCache.txt"
        return (self.out / "build.ninja").exists() and f"CUBE_APP:PATH={self.work.as_posix()}\n" in cache.read_text("utf-8", "replace")

    def _call(self, words, found):
        words = [shutil.which(words[0], path=self.env["PATH"]) or words[0]] + words[1:]
        extra = {"creationflags": subprocess.CREATE_NO_WINDOW} if WINDOWS else {}
        p = subprocess.Popen(words, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=self.env, cwd=ROOT, **extra)
        for raw in iter(p.stdout.readline, b""):
            line = raw.decode("utf-8", "replace").rstrip()
            step = re.match(r"^\[(\d+)/(\d+)\]", line)
            if step:
                events.add("progress", [int(step[1]), int(step[2])])
            m = self.ERROR.match(line)
            if m:
                item = {"file": Path(m["file"]).name, "line": int(m["line"]), "kind": m["kind"], "text": m["text"].strip()}
                if item not in found:
                    found.append(item)
                    events.add("problem", item)
            elif line and not step and not line.startswith(("-- ", "FAILED:", "ninja:")) and "/nologo" not in line and " -o " not in line:
                events.add("build_line", line[:400])
        return p.wait()

    def build(self):
        if not self.lock.acquire(blocking=False):
            return
        try:
            self.last = stamp(self.work)
            events.add("build", {"state": "started"})
            began, found = time.time(), []
            try:
                self.env = self.env or self._tools()
                ok = self._ready() or not self._call(["cmake", "-S", str(ROOT), "-B", str(self.out), "-G", "Ninja", "-DCMAKE_BUILD_TYPE=Release",
                                     f"-DCUBE_APP={self.work.as_posix()}", "--log-level=WARNING"]
                                    + (["-DCMAKE_C_COMPILER=cl"] if WINDOWS else []), found)
                ok = ok and not self._call(["cmake", "--build", str(self.out), "--target", "cube_web"], found)
            except (RuntimeError, OSError) as problem:
                events.add("build", {"state": "failed", "why": str(problem)})
                return
            if ok:                      # run a copy, so the next build can replace the original
                self.run.mkdir(parents=True, exist_ok=True)
                self.count += 1
                name = "cube_web" + (".exe" if WINDOWS else "")
                new = self.run / f"{os.getpid()}-{self.count}-{name}"
                shutil.copy2(self.out / name, new)
                old, self.program = self.program, new
                self.cube.start(new)
                if old:
                    old.unlink(missing_ok=True)
            events.add("build", {"state": "done" if ok else "failed", "seconds": round(time.time() - began, 1),
                                 "why": "" if ok else "The last version that worked is still running." if self.program else ""})
        finally:
            self.lock.release()


def files_in(work):
    for folder in ("ui", "."):
        for p in sorted((work / folder).glob("*.[ch]")):
            yield p


def stamp(work):
    return {str(p): p.stat().st_mtime_ns for p in list(files_in(work)) + sorted((work / "assets").glob("*.[ch]"))}


def listing(work):
    rows = []
    for p in list(files_in(work)) + sorted((work / "assets").glob("*.[ch]")):
        big = p.stat().st_size > BIG
        rows.append({"name": p.name, "folder": "" if p.parent == work else p.parent.name, "size": p.stat().st_size,
                     "text": None if big else p.read_text("utf-8", "replace"),
                     "added": not (APP / p.relative_to(work)).exists()})
    return rows


def place(work, name):
    """Where an uploaded file goes. A name that is already there replaces that file, anything else is a new screen."""
    if not NAME.match(name):
        raise ValueError("Files need a plain name ending in .c or .h")
    for folder in ("ui", "assets", "."):
        if (work / folder / name).exists():
            return work / folder / name
    return work / "ui" / name


def fetch_lvgl():
    if (LVGL / "lvgl-9.6.1").is_dir():
        return
    print("The screens are drawn with LVGL 9.6.1, which isn't here yet.")
    if input("Download it from github.com/lvgl now? [y/N] ").strip().lower() != "y":
        sys.exit("Nothing was downloaded.")
    LVGL.mkdir(parents=True, exist_ok=True)
    data = urllib.request.urlopen(LVGL_URL).read()
    if hashlib.sha256(data).hexdigest() != LVGL_SHA256:
        sys.exit("The download isn't the file this project was tested with, so it wasn't used.")
    zipped = LVGL / "lvgl.zip"
    zipped.write_bytes(data)
    with zipfile.ZipFile(zipped) as z:
        z.extractall(LVGL)
    zipped.unlink()


def make_handler(work, project, cube, builder, token, port):
    hosts = {f"127.0.0.1:{port}", f"localhost:{port}"}

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *a):
            pass

        def reply(self, body=b"", kind="application/json", code=200, **headers):
            if not isinstance(body, bytes):
                body = json.dumps(body).encode()
            self.send_response(code)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            for k, v in headers.items():
                self.send_header(k.replace("_", "-"), v)
            self.end_headers()
            self.wfile.write(body)

        def allowed(self, query):
            """Other websites can't read the token, so they can't use this to run code."""
            given = self.headers.get("X-Cube") or query.get("key", [""])[0]
            if self.headers.get("Host") in hosts and secrets.compare_digest(given.encode(), token.encode()):
                return True
            self.reply({"error": "Open the page again from the address serve.py printed."}, code=403)
            return False

        def do_GET(self):
            url = urlparse(self.path)
            query = parse_qs(url.query)
            if url.path == "/":
                if self.headers.get("Host") not in hosts:
                    return self.reply({"error": "Wrong address"}, code=403)
                page = (HERE / "page.html").read_text("utf-8")
                info = {"key": token, "folder": str(work), "project": project, "parts": PARTS}
                return self.reply(page.replace("/*INFO*/null", json.dumps(info).replace("<", "\\u003c")).encode(), "text/html; charset=utf-8",
                                  Content_Security_Policy="default-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; frame-ancestors 'none'")
            if not self.allowed(query):
                return
            if url.path == "/files":
                return self.reply(listing(work))
            if url.path == "/now":
                return self.reply({**cube.setup, "missing": cube.missing, "running": bool(cube.process), "building": builder.lock.locked()})
            if url.path == "/frame":
                seen = int(query.get("n", ["0"])[0])
                with cube.changed:
                    if cube.number == seen:
                        cube.changed.wait(5)
                    n, data = cube.number, cube.frame
                return self.reply(data if n != seen else b"", "application/octet-stream", X_Number=str(n))
            if url.path == "/events":
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream")
                self.send_header("Cache-Control", "no-store")
                self.send_header("Connection", "close")
                self.end_headers()
                self.close_connection = True
                seat = events.first       # a page that opens late still sees how the last build went
                try:
                    while True:
                        new, seat = events.after(seat, 10)
                        states = [i for i, (kind, _) in enumerate(new) if kind == "state"]
                        for i, (kind, data) in enumerate(new):
                            if kind != "state" or i == states[-1]:
                                self.wfile.write(f"event: {kind}\ndata: {json.dumps(data)}\n\n".encode())
                        if not new:
                            self.wfile.write(b": still here\n\n")
                        self.wfile.flush()
                except OSError:
                    return
                return
            self.reply({"error": "Not found"}, code=404)

        def do_POST(self):
            url = urlparse(self.path)
            size = int(self.headers.get("Content-Length") or 0)
            if size > LIMIT:
                self.close_connection = True
                return self.reply({"error": "That file is too big. The limit is 8 MB."}, code=413)
            body = self.rfile.read(size)
            if not self.allowed({}):
                return
            try:
                data = json.loads(body or b"{}")
                if url.path == "/input":
                    lines = [x for x in data["lines"] if isinstance(x, str) and re.fullmatch(r"[a-z]+( -?\d+){0,6}", x)]
                    cube.send(lines[:50])
                elif url.path == "/save":
                    path = place(work, data["name"])
                    path.write_text(data["text"], "utf-8", newline="\n")
                    builder.last = stamp(work)
                    return self.reply({"name": path.name})
                elif url.path == "/remove":
                    path = place(work, data["name"])
                    if (APP / path.relative_to(work)).exists():
                        raise ValueError("Only files you added can be removed")
                    kept = work.parent / "removed"
                    kept.mkdir(exist_ok=True)
                    path.replace(kept / f"{int(time.time())} {path.name}")
                    builder.last = stamp(work)
                elif url.path == "/build":
                    threading.Thread(target=builder.build, daemon=True).start()
                elif url.path == "/restart":
                    cube.missing = [p for p in data.get("missing", []) if p in PARTS]
                    if builder.program:
                        cube.start(builder.program)
                elif url.path == "/reset":
                    if project:
                        return self.reply({"error": "These are the project's own files. Use git to undo changes."}, code=400)
                    fresh_copy(work)
                    threading.Thread(target=builder.build, daemon=True).start()
                else:
                    return self.reply({"error": "Not found"}, code=404)
                self.reply({"ok": True})
            except (ValueError, KeyError, TypeError) as problem:
                self.reply({"error": str(problem)}, code=400)

    return Handler


def fresh_copy(work):
    """Puts the project's screens in the test folder. Your changes are kept beside it, never thrown away."""
    if work.exists():
        work.rename(work.with_name(time.strftime("changes %Y-%m-%d %H.%M.%S")))
    shutil.copytree(APP, work)


def watch(work, builder):
    """Builds again when a file is changed in another editor."""
    while True:
        time.sleep(1)
        now = stamp(work)
        if builder.last is not None and now != builder.last and not builder.lock.locked():
            time.sleep(.3)              # let the editor finish writing
            events.add("files", {})
            builder.build()


def main():
    ask = argparse.ArgumentParser(description="Tests the desk cube's screens in a browser.")
    ask.add_argument("--project", action="store_true", help="work on the project's own files in firmware/app")
    ask.add_argument("--port", type=int, default=8480)
    ask.add_argument("--no-browser", action="store_true")
    choice = ask.parse_args()
    fetch_lvgl()
    work = APP if choice.project else ROOT / "build" / "tester" / "app"
    if not work.exists():
        work.parent.mkdir(parents=True, exist_ok=True)
        fresh_copy(work)
    for old in (ROOT / "build" / "tester" / "run").glob("*cube_web*"):
        try:
            old.unlink()
        except OSError:                 # another copy of the tester is using it
            pass
    cube = Cube()
    builder = Builder(work, cube)
    token = secrets.token_urlsafe(24)
    try:
        server = ThreadingHTTPServer(("127.0.0.1", choice.port), make_handler(work, choice.project, cube, builder, token, choice.port))
    except OSError:
        sys.exit(f"Port {choice.port} is busy. Is the tester already open? Try --port {choice.port + 1}")
    server.daemon_threads = True
    address = f"http://127.0.0.1:{choice.port}"
    print(f"UI tester: {address}\nTesting:   {work}\nPress Ctrl+C to stop.")
    threading.Thread(target=builder.build, daemon=True).start()
    threading.Thread(target=watch, args=(work, builder), daemon=True).start()
    if not choice.no_browser:
        webbrowser.open(address)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        cube.stop()
        if builder.program:
            builder.program.unlink(missing_ok=True)


if __name__ == "__main__":
    main()
