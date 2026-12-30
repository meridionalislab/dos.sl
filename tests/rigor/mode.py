"""mode serial syntax and bios effects on the original us 4.00 disk."""
from pathlib import Path
import tempfile

import reference
import serial


def case(tail, text, level=0):
    return 'mode ' + tail, level, ('\r\n' + text + '\r\n').encode(), b''


def status(tail, retry='NONE'):
    return case(tail, 'Status for device COM1:\r\n-----------------------\r\nRETRY=' + retry)


def invalid(tail, value):
    return case(tail, 'Invalid parameter - ' + value, 1)


def unsupported(tail, value):
    return case(tail, 'Function not supported on this computer - ' + value, 1)


RATES = [(11, 110), (15, 150), (30, 300), (60, 600),
         (12, 1200), (24, 2400), (48, 4800), (96, 9600)]
CASES = [case(f'com1:{rate}', f'COM1: {baud},e,7,{2 if baud == 110 else 1},-')
         for short, baud in RATES for rate in (short, baud)]
CASES += [
    status('com'), status('com1:'), status('com1 /status'), status('com1:/stat'),
    case('com1:96,n,8,1,p', 'COM1: 9600,n,8,1,p'), status('com1', 'B'),
    case('com1:96,,8,,r', 'COM1: 9600,e,8,1,r'), status('com1 /sta', 'R'),
    case('com1:11,o,7,1,e', 'COM1: 110,o,7,1,e'), status('com1', 'E'),
    case('com1:baud=24 parity=none stop=2 data=8 retry=b', 'COM1: 2400,n,8,2,b'),
    unsupported('com1:19200', '19200'), status('com1', 'B'),
    case('com1:96,N,8,1,none', 'COM1: 9600,n,8,1,-'), status('com1'),
    case('COM:96,even,8,2', 'COM1: 9600,e,8,2,-'),
    case('com1:baud = 96 parity = o', 'COM1: 9600,o,7,1,-'),
    case('com1 9600 n 8 1', 'COM1: 9600,n,8,1,-'),
    case('com1:12,,,2', 'COM1: 1200,e,7,2,-'),
    case('com1:96,n data=8 stop=1', 'COM1: 9600,n,8,1,-'),
    case('com1:baud=96,parity=odd,data=8,stop=1,retry=p', 'COM1: 9600,o,8,1,p'),
    case('com1:96,,,,', 'COM1: 9600,e,7,1,-'),
    case('com1:96:odd:8:2', 'COM1: 9600,o,8,2,-'),
    case('com1,96,n,8,1', 'COM1: 9600,n,8,1,-'),
    case('com1:96,n,8,1,p,', 'COM1: 9600,n,8,1,p'),
    case('com1:96', 'COM1: 9600,e,7,1,-'), status('com1'),
    case('com2', 'Illegal device name - COM2', 1),
    case('com3:2400', 'Illegal device name - COM3', 1),
    case('com4:96,n,8,2', 'Illegal device name - COM4', 1),
    case('com1:retry=p', 'Baud rate required', 1),
    case('com2:parity=n', 'Baud rate required', 1),
    case('com1:baud=', 'Parameter format not correct - baud=', 1),
    case('com1:96,n,8,1,p,x', 'Invalid number of parameters', 1),
    case('com1 /sta /sta', 'Invalid number of parameters', 1),
    case('com1 /st', 'Invalid switch - /st', 1), case('/?', 'Invalid switch - /?', 1),
    invalid('com1:baud=9600 baud=2400', 'baud=2400'),
    invalid('com1:baud=96 parity=n parity=e', 'parity=e'),
    invalid('com1:baud=96,n', 'n'), invalid('com1:96,n,8,1,x', 'x'),
    invalid('com1:96,n,9', '9'), invalid('com1:96,n,8,3', '3'),
    invalid('com1:96,q', 'q'), invalid('com1:,,8', ' '),
    invalid('com1:baud=9600 retry=busy', 'retry=busy'),
    invalid('com1:BAD=4', 'BAD=4'), invalid('com1:096', '096'),
    invalid('com5:96', 'com5'), invalid('com0:', 'com0:'), invalid('foo', 'foo'),
    invalid('com2:bad', 'bad'), invalid('com1:38400', '38400'),
    unsupported('com1:19', '19'), unsupported('com1:96,n,8,1.5', '1.5'),
    unsupported('com1:96,m,8', 'm'), unsupported('com1:96,space', 'space'),
    unsupported('com1:96,n,5', '5'), unsupported('com1:96,n,6', '6'),
    unsupported('com1:baud=19200', 'baud=19200'),
]
EFFECTS = [(f'mode com1:{short}', 0x1e if short == 11 else 0x1a, 115200 // baud)
           for short, baud in RATES] + [
    # explicit stop=2 changes the message. the at initializer sees bit 2 clear.
    ('mode com1:96,n,8,2,p', 3, 12), ('mode com1:11,e,7,1', 0x1a, 1047),
    ('mode com1:1200,o,7,1', 10, 96), ('mode com1:baud=24 parity=N data=8', 3, 48),
    ('mode com1:96,n,8,3', 2, 1047),
]


def exercise(folder):
    for i in range(0, len(CASES), 20):
        group = folder / str(i)
        group.mkdir()
        reference.utility_cases(group, 'mode', CASES[i:i+20])
    print(f'MODE matched {len(CASES)} command outputs and error levels')
    serial.check(folder, EFFECTS)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        exercise(Path(work))
