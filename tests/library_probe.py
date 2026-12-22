import json
import socket
import sys
from pathlib import Path

from test_catalog_package import pack, seal, song
from websockets.exceptions import InvalidStatus
from websockets.sync.client import connect

RACE = "ws://orbeat.nasirk.ca/race"
ORIGIN = "https://orbeat.nasirk.ca"
ARCHIVE = Path("/tmp/synthetic.zip")


def local_socket(path):
    sock = socket.create_connection(("127.0.0.1", 80), timeout=5)
    return connect(RACE + path, origin=ORIGIN, sock=sock, proxy=None)


def page():
    with local_socket("/library") as ws:
        ws.send(json.dumps({"type": "list", "offset": 0}))
        reply = json.loads(ws.recv(timeout=5))
        assert reply["type"] == "page"
        return reply["items"]


def publish():
    data, offer = pack(seal(song()))
    ARCHIVE.write_bytes(data)
    assert page() == []
    with local_socket("/library") as ws:
        ws.send(json.dumps({"type": "put", "permission": False, "offer": offer}))
        assert json.loads(ws.recv(timeout=5))["type"] == "error"
    with local_socket("/library") as ws:
        ws.send(json.dumps({"type": "put", "permission": True, "offer": offer}))
        assert json.loads(ws.recv(timeout=5))["type"] == "send"
        ws.send(data)
        assert ws.recv(timeout=5) == "ok"
        assert json.loads(ws.recv(timeout=5))["type"] == "published"


def download():
    (offer,) = page()
    with local_socket("/library") as ws:
        ws.send(json.dumps({"type": "get", "digest": offer["digest"]}))
        assert json.loads(ws.recv(timeout=5))["type"] == "file"
        assert ws.recv(timeout=5) == ARCHIVE.read_bytes()
        ws.send("ok")

    try:
        for _ in range(11):
            page()
    except InvalidStatus as exc:
        assert exc.response.status_code == 429
    else:
        raise AssertionError("Library requests were not rate limited")
    with local_socket(""):
        pass


if __name__ == "__main__":
    {"publish": publish, "download": download}[sys.argv[1]]()
