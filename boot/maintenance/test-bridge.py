"""Use an isolated loopback and PTY to check first-time gadget setup and forced SSH."""
import os
from pathlib import Path
import runpy
import signal
import socket
import subprocess
import sys
import termios
import time

root = Path(sys.argv[1])
master, slave = os.openpty()
settings = termios.tcgetattr(slave)
settings[4] = settings[5] = termios.B9600
termios.tcsetattr(slave, termios.TCSANOW, settings)
port = root / 'dev/ttyGS0'
port.touch()
subprocess.run(['mount', '--bind', os.ttyname(slave), port], check=True)
relay = runpy.run_path('boot/usb/serial.py')['relay']
with socket.socket() as listener:
    listener.bind(('127.0.0.1', 0))
    listener.listen()
    listener.settimeout(8)
    number = str(listener.getsockname()[1])
    hosts = root / 'run/hosts'
    hosts.write_text('[127.0.0.1]:' + number + ' ' + (root / 'run/host.pub').read_text())
    server = subprocess.Popen(['chroot', root, '/bin/bash', '/bin/usb', '--maintenance'],
                              start_new_session=True, stdout=subprocess.DEVNULL,
                              stderr=subprocess.PIPE)
    try:
        for _ in range(100):
            if (root / 'run/t515/sshd.pid').exists() or server.poll() is not None:
                break
            time.sleep(.05)
        gadget = root / 'sys/kernel/config/usb_gadget/t515'
        assert (gadget / 'configs/c.1/acm.usb0').is_symlink()
        assert (gadget / 'UDC').read_text().strip() == 'simulated'
        for command, expected in [('invalid', 2), ('candidate', 1)]:
            client = subprocess.Popen([
                'ssh', '-F', '/dev/null', '-T', '-o', 'BatchMode=yes',
                '-o', 'StrictHostKeyChecking=yes', '-o', 'IdentitiesOnly=yes',
                '-o', 'UserKnownHostsFile=' + str(hosts), '-i', '.local/device/id',
                '-p', number, 'root@127.0.0.1', command], stdin=subprocess.DEVNULL)
            conn, _ = listener.accept()
            child = os.fork()
            if child == 0:
                os.dup2(conn.fileno(), 0)
                os.dup2(conn.fileno(), 1)
                try:
                    relay(master)
                finally:
                    os._exit(0)
            conn.close()
            try:
                assert client.wait(timeout=15) == expected
            finally:
                client.kill()
                os.waitpid(child, 0)
        settings = termios.tcgetattr(slave)
        assert settings[4:6] == [termios.B9600, termios.B9600]
        assert not settings[3] & (termios.ECHO | termios.ICANON)
        assert not settings[1] & termios.OPOST
        print('PTY and forced SSH checks passed')
    finally:
        if server.poll() is None:
            os.killpg(server.pid, signal.SIGTERM)
        logs = server.communicate(timeout=4)[1].decode()
        for line in logs.splitlines():
            if 'SHA256:' not in line:
                print(line, file=sys.stderr)
