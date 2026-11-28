"""The network guard in conftest.py: a test that opens a connection fails."""

import socket
import urllib.request

import pytest

from tests.conftest import NetworkAttempted


def test_connecting_a_socket_fails():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        with pytest.raises(NetworkAttempted):
            sock.connect(("192.0.2.1", 443))
        with pytest.raises(NetworkAttempted):
            sock.connect_ex(("192.0.2.1", 443))


def test_create_connection_fails():
    with pytest.raises(NetworkAttempted):
        socket.create_connection(("192.0.2.1", 443))


def test_urlopen_fails():
    with pytest.raises(Exception) as caught:
        urllib.request.urlopen("https://192.0.2.1/", timeout=1)
    assert "a test tried to connect" in str(caught.value)


def test_local_sockets_still_connect(tmp_path):
    path = str(tmp_path / "s")
    with socket.socket(socket.AF_UNIX) as server:
        server.bind(path)
        server.listen(1)
        with socket.socket(socket.AF_UNIX) as client:
            client.connect(path)
