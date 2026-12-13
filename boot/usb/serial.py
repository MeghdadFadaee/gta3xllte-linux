import os, select, sys, tty, termios, time
from pathlib import Path
ports = []
for p in Path('/sys/class/tty').glob('ttyACM*'):
    for node in p.resolve().parents:
        serial = node / 'serial'
        if serial.exists() and serial.read_text().strip() == 'T515LAB':
            ports.append('/dev/' + p.name)
            break
if len(ports) != 1:
    sys.exit('Expected one T515LAB ACM port')
fd = os.open(ports[0], os.O_RDWR | os.O_NOCTTY)
tty.setraw(fd)
time.sleep(.4)
termios.tcflush(fd, termios.TCIOFLUSH)
os.write(fd,b'T515-SSH\n')
if not select.select([fd],[],[],8)[0]:
    sys.exit('No SSH banner via ACM')
while True:
    for source in select.select([fd,0],[],[])[0]:
        chunk=os.read(source,16384)
        if not chunk:
            sys.exit(0)
        while chunk:
            chunk=chunk[os.write(1 if source==fd else fd,chunk):]
