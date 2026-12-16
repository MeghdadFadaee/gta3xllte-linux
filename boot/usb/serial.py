import fcntl
import os
import select
import sys
import termios
import time
import tty
from pathlib import Path


def find_port():
    ports = []
    for path in Path('/sys/class/tty').glob('ttyACM*'):
        for node in path.resolve().parents:
            serial = node / 'serial'
            if serial.exists() and serial.read_text().strip() == 'T515LAB':
                ports.append('/dev/' + path.name)
                break
    if len(ports) != 1:
        sys.exit('Expected one T515LAB ACM port')
    return ports[0]


def send_all(fd, data):
    while data:
        count = os.write(fd, data)
        if count == 0:
            sys.exit('ACM connection closed')
        data = data[count:]


def greet(fd):
    termios.tcflush(fd, termios.TCIOFLUSH)
    send_all(fd, b'T515-SSH\n')
    deadline = time.monotonic() + 8
    banner = bytearray()
    while not banner.endswith(b'\n'):
        remaining = deadline - time.monotonic()
        if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
            return None
        byte = os.read(fd, 1)
        if not byte:
            sys.exit('ACM disconnected')
        if len(banner) >= 255:
            return None
        banner.extend(byte)
    return banner if banner.startswith(b'SSH-2.0-') else None


def relay(fd):
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        sys.exit('ACM port already in use')
    tty.setraw(fd)
    time.sleep(0.4)
    # Retry only the greeting. Never replay a command or SSH client data.
    started = time.monotonic()
    banner = greet(fd)
    if not banner:
        # Allow the diagnostic sshd to expire a disconnected client.
        time.sleep(max(0, started + 16 - time.monotonic()))
        banner = greet(fd)
    if not banner:
        sys.exit('No valid SSH banner via ACM')
    send_all(1, banner)
    while True:
        for source in select.select([fd, 0], [], [])[0]:
            chunk = os.read(source, 16384)
            if not chunk:
                return
            send_all(1 if source == fd else fd, chunk)


if __name__ == '__main__':
    relay(os.open(find_port(), os.O_RDWR | os.O_NOCTTY))
