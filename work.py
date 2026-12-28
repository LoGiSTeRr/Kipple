# work.py <label>: everyday jobs with the clock running. One line per job: label, job, seconds. "leave <gb>" sets how much space is left.
import fcntl, os, shutil, struct, subprocess, sys, time
H = os.path.expanduser("~"); W = H + "/lab/w"; os.makedirs(W, exist_ok=True); FILL = H + "/lab/fill"
def free(): s = os.statvfs(H); return s.f_bavail * s.f_frsize / 1e9
def sync(fd): fcntl.fcntl(fd, 51)  # F_FULLFSYNC: until it's on the disk
def leave(gb):
    """Takes space away or gives it back until gb are free. The space is reserved, not written."""
    if os.path.exists(FILL): os.remove(FILL); subprocess.run(["sync"]); time.sleep(6)
    take = int((free() - gb) * 1e9)
    if take <= 0: return
    fd = os.open(FILL, os.O_CREAT | os.O_RDWR); left = take
    while left > 0:
        n = min(left, 8 * 10**9)
        fcntl.fcntl(fd, 42, struct.pack("Iiqqq", 4, 3, 0, n, 0)); left -= n  # F_PREALLOCATE, F_ALLOCATEALL at the end of the file
    os.ftruncate(fd, take); sync(fd); os.close(fd); time.sleep(4)
def clock(label, name, f):
    subprocess.run(["sudo", "purge"]); time.sleep(1); t = time.perf_counter()
    try: f(); r = f"{time.perf_counter() - t:.2f}"
    except Exception as e: r = "failed: " + repr(e)[:80]
    print(f"{label}\t{name}\t{r}", flush=True)
def write():
    b = os.urandom(32 * 2**20); fd = os.open(W + "/big", os.O_CREAT | os.O_WRONLY | os.O_TRUNC)
    for _ in range(32): os.write(fd, b)
    sync(fd); os.close(fd)
def read():
    with open(W + "/big", "rb", buffering=0) as f:
        while f.read(8 * 2**20): pass
def run(*c): subprocess.run(c, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
def suite(label):
    clock(label, "write 1 GB", write); clock(label, "read 1 GB", read); os.remove(W + "/big")
    clock(label, "copy a folder", lambda: (run("cp", "-R", H + "/lab/many", W + "/many"), run("sync")))
    clock(label, "search a folder", lambda: subprocess.run(["grep", "-r", "zzz-nothing", W + "/many"], stdout=subprocess.DEVNULL))
    clock(label, "delete it", lambda: (shutil.rmtree(W + "/many"), run("sync")))
    clock(label, "unzip", lambda: (run("ditto", "-xk", H + "/lab/many.zip", W + "/un"), run("sync"))); shutil.rmtree(W + "/un", ignore_errors=True)
    clock(label, "compile", lambda: run("swiftc", "-O", "-o", W + "/ui", "ui.swift"))
if __name__ == "__main__":
    if sys.argv[1] == "leave": leave(float(sys.argv[2])); print(f"{free():.1f} GB free")
    elif sys.argv[1] == "free": print(f"{free():.1f}")
    else: suite(sys.argv[1])
