"""One bounded nutrition request per systemd socket instance. Never log the payload."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def review(data, executable, credential):
    if len(data) > 524288 or not data.endswith(b"\n"):
        return {"error": "requete_invalide"}
    request = json.loads(data)
    prompt = request["prompt"]
    if set(request) != {"prompt"} or not isinstance(prompt, str) or not prompt.startswith(
        "Tu proposes une alternative pour UN créneau."
    ):
        return {"error": "requete_invalide"}
    with tempfile.TemporaryDirectory() as home, credential.open("rb") as token:
        fd = token.fileno()
        env = {
            "PATH": os.defpath,
            "LANG": "C.UTF-8",
            "HOME": home,
            "CLAUDE_CODE_OAUTH_TOKEN_FILE_DESCRIPTOR": str(fd),
            "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
            "DISABLE_AUTOUPDATER": "1",
        }
        try:
            result = subprocess.run(
                [executable, "-p", "--model", "opus", "--output-format", "text",
                 "--no-session-persistence", "--strict-mcp-config", "--setting-sources",
                 "", "--tools", "", "--no-chrome", "--disable-slash-commands"],
                env=env, cwd=home, input=prompt, text=True, capture_output=True,
                timeout=85, pass_fds=(fd,), check=False,
            )
        except subprocess.TimeoutExpired:
            return {"error": "delai"}
    if result.returncode or not result.stdout.lstrip().startswith(("{", "```")):
        error = (result.stdout + result.stderr).lower()
        if "expired" in error or "expiré" in error:
            return {"error": "identification_expiree"}
        if any(s in error for s in ("401", "authentication", "/login", "not logged in", "oauth")):
            return {"error": "identification_requise"}
        return {"error": "indisponible"}
    if len(result.stdout.encode()) > 65536:
        return {"error": "reponse_invalide"}
    return {"text": result.stdout}


if __name__ == "__main__":
    try:
        answer = review(sys.stdin.buffer.readline(524289), sys.argv[1],
                        Path(os.environ["CREDENTIALS_DIRECTORY"]) / "oauth")
    except (ValueError, KeyError, TypeError, OSError):
        answer = {"error": "indisponible"}
    print(json.dumps(answer, ensure_ascii=False), flush=True)
