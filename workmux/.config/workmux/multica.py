"""Open a second client for Multica's active OpenCode conversations."""

import fcntl
import json
import os
import re
import shutil
import subprocess
import time
from datetime import datetime
from functools import lru_cache
from pathlib import Path
from urllib.parse import urlencode

ERRORS = (
    OSError,
    subprocess.SubprocessError,
    ValueError,
    KeyError,
    TypeError,
    AttributeError,
)


@lru_cache(maxsize=1)
def runtime_env():
    if all(shutil.which(cmd) for cmd in ("multica", "opencode")):
        return os.environ
    output = subprocess.check_output(
        [os.environ.get("SHELL", "/bin/sh"), "-lic", "printenv PATH"],
        cwd=Path.home(),
        stdin=subprocess.DEVNULL,
        text=True,
        timeout=5,
    )
    shell_path = output.rstrip("\n").rpartition("\n")[2]
    path = os.pathsep.join(filter(None, (os.environ.get("PATH"), shell_path)))
    for cmd in ("multica", "opencode"):
        if not shutil.which(cmd, path=path):
            raise FileNotFoundError(f"{cmd} missing from tmux and shell PATH")
    return dict(os.environ, PATH=path)


def output(*args):
    return subprocess.check_output(
        args, timeout=5, stdin=subprocess.DEVNULL, env=runtime_env(), text=True
    )


def api(path):
    return json.loads(output("opencode", "api", "get", path))


def launches():
    runs = {}
    resuming = {}
    for line in output("multica", "daemon", "logs", "-n", "2000").splitlines():
        start = re.fullmatch(
            r"\S+ INF starting agent component=daemon task=([a-f0-9-]+) "
            r"provider=opencode workdir=(.+?) model=.* resume_reachable=(true|false)",
            line,
        )
        if start:
            task_id, directory, resume = start.groups()
            if resume == "false":
                runs[task_id] = (directory, None)
            else:
                runs.pop(task_id, None)
                resuming[task_id] = directory
        resumed = re.fullmatch(
            r"\S+ INF resuming session component=daemon task=([a-f0-9-]+) "
            r"session_id=(ses_\w+)",
            line,
        )
        if resumed and resumed[1] in resuming:
            runs[resumed[1]] = (resuming.pop(resumed[1]), resumed[2])
    return runs


def find_root(directory, started_at):
    since = (
        datetime.fromisoformat(started_at.replace("Z", "+00:00")).timestamp() * 1000
        if started_at
        else 0
    )
    params = {"directory": directory, "parentID": "null", "limit": 100}
    sid = None
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        page = api("/api/session?" + urlencode(params))
        for root in page["data"]:
            if root["time"]["created"] < since:
                continue
            if sid and sid != root["id"]:
                raise ValueError("Multiple root sessions in task directory")
            sid = root["id"]
        cursor = (page.get("cursor") or {}).get("next")
        if not cursor or len(page["data"]) < 100:
            return sid
        params = {"cursor": cursor, "limit": 100}
    raise TimeoutError("Session lookup timed out")


def attach(task, run):
    task_id = task["task_id"]
    if run is None:
        if not task.get("issue_id"):
            raise ValueError("No launch record for chat")
        records = json.loads(
            output(
                "multica",
                "issue",
                "runs",
                task["issue_id"],
                "--active",
                "--output",
                "json",
            )
        )
        record = next((r for r in records if r["id"] == task_id), None)
        if not record:
            return False
        directory = record["work_dir"]
        sid = (record.get("result") or {}).get("session_id")
        started_at = None
    else:
        directory, sid = run
        if directory and directory.startswith('"'):
            directory = json.loads(directory)
        started_at = task.get("started_at")
    if not directory or not os.path.isdir(directory):
        return False
    if not sid:
        sid = find_root(directory, started_at)
        if not sid:
            return False
    if not re.fullmatch("ses_[a-zA-Z0-9]+", sid):
        raise ValueError("Invalid OpenCode session ID")
    current = api("/api/session/" + sid)["data"]
    if current["id"] != sid or current["location"]["directory"] != directory:
        raise ValueError("OpenCode session and task directory disagree")
    panes = output("tmux", "list-panes", "-a", "-F", "#{pane_start_command}")
    if any(cmd.endswith(" --session " + sid) for cmd in panes.splitlines()):
        return True
    name = task.get("issue_identifier") or "chat"
    label = re.sub(r"[^a-zA-Z0-9_-]", "_", name)[:48]
    target = f"multica-{label}-{task_id[-12:]}"
    output(
        "tmux",
        "new-session",
        "-d",
        "-s",
        target,
        "-c",
        directory,
        "-e",
        "PATH=" + runtime_env()["PATH"],
        "opencode",
        "--session",
        sid,
    )
    return True


def sync(opened):
    status = json.loads(output("multica", "daemon", "status", "--output", "json"))
    tasks = {}
    error = ""
    for task in status.get("active_tasks") or []:
        if (
            not isinstance(task, dict)
            or not isinstance(task.get("task_id"), str)
            or not re.fullmatch(r"[0-9a-f-]{36}", task["task_id"])
        ):
            error = "Malformed Multica task"
        elif task.get("provider") == "opencode" and task.get("phase") == "running":
            tasks[task["task_id"]] = task
    opened.intersection_update(tasks)
    pending = tasks.keys() - opened
    if pending:
        try:
            runs = launches()
        except ERRORS as exc:
            error = str(exc)
            runs = {}
        for task_id in sorted(pending):
            try:
                if attach(tasks[task_id], runs.get(task_id)):
                    opened.add(task_id)
            except ERRORS as exc:
                error = f"{task_id}: {exc}"
    return error


def watch():
    with open(__file__) as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        opened = set()
        last_error = None
        server = int(os.environ["TMUX"].rsplit(",", 2)[1])
        while True:
            try:
                os.kill(server, 0)
            except ProcessLookupError:
                return
            try:
                error = sync(opened)
            except ERRORS as exc:
                error = str(exc)
            if error != last_error:
                try:
                    subprocess.run(
                        ["tmux", "set-option", "-g", "@multica-error", error[:240]],
                        check=True,
                        timeout=5,
                    )
                except (OSError, subprocess.SubprocessError):
                    pass
                else:
                    last_error = error
            time.sleep(5)


if __name__ == "__main__":
    watch()
