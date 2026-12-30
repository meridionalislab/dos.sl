"""compare graftabl output and exit codes against dos 4.00"""

from pathlib import Path
import tempfile

import reference
from images import ROOT

HELP = (b'\r\nDOS command line parameters supported:\r\n\n'
        b'    /STA - Request Status only\r\n'
        b'    ?    - Display this summary of parameters\r\n\r\n'
        b'    Code Pages available:\r\n'
        b'    437  - USA Graphic Character Set\r\n'
        b'    850  - Multi-lingual Graphic Character Set\r\n'
        b'    860  - Portuguese Graphic Character Set\r\n'
        b'    863  - Canadian French Graphic Character Set\r\n'
        b'    865  - Nordic Graphic Character Set\r\n')


def active(page):
    return f'Active Code Page: {page}\r\n'.encode()


def previous(page):
    return f'Previous Code Page: {page}\r\n'.encode()


# the default loads page 437 and repeating a page prints only the previous page
CASES = [
    ('graftabl /sta', 2, active('None'), b''),
    ('graftabl /STATUS', 2, active('None'), b''),
    ('graftabl ?', 2, active('None') + HELP, b''),
    ('graftabl /?', 3, active('None') + HELP, b'Invalid switch -  /?'),
    ('graftabl 0437', 3, active('None') + HELP, b'Parameter value not allowed -  0437'),
    ('graftabl /sta 437', 3, active('None') + HELP, b'Too many parameters - 437'),
    ('graftabl/StA', 2, active('None'), b''),
    ('graftabl', 0, previous('None') + active(437), b''),
    ('graftabl /status', 1, active(437), b''),
    ('graftabl 437', 1, previous(437), b''),
    ('graftabl ?', 1, active(437) + HELP, b''),
    ('graftabl 850', 1, previous(437) + active(850), b''),
    ('chcp', 1, b'Active code page: 437\r\n', b''),
    ('graftabl /sta', 1, active(850), b''),
    ('graftabl 860', 1, previous(850) + active(860), b''),
    ('graftabl/status', 1, active(860), b''),
    ('graftabl 863', 1, previous(860) + active(863), b''),
    ('GRAFTABL   /sTaTuS', 1, active(863), b''),
    ('graftabl 865', 1, previous(863) + active(865), b''),
    ('graftabl /sta', 1, active(865), b''),
    ('graftabl 437', 1, previous(865) + active(437), b''),
    ('graftabl', 1, previous(437), b''),
    ('graftabl /status', 1, active(437), b''),
]

# parser errors reach the screen while the active page and help go to stdout
REJECTED = [
    ('graftabl/?', b'Invalid switch - /?'),
    ('graftabl /st', b'Invalid switch -  /st'),
    ('graftabl /stat', b'Invalid switch -  /stat'),
    ('graftabl /statu', b'Invalid switch -  /statu'),
    ('graftabl /sta /status', b'Too many parameters - /status'),
    ('graftabl 850/sta', b'Too many parameters - /sta'),
    ('graftabl ? /x', b'Too many parameters - /x'),
    ('graftabl 437 850', b'Too many parameters - 850'),
    ('graftabl 437, 850', b'Too many parameters -  850'),
    ('graftabl 437,,', b'Too many parameters - ,'),
    ('graftabl 437/1', b'Too many parameters - /1'),
    ('graftabl 999', b'Parameter value not allowed -  999'),
    ('graftabl   abc', b'Parameter value not allowed -    abc'),
    ('graftabl +437', b'Parameter value not allowed -  +437'),
    ('graftabl 437x', b'Parameter value not allowed -  437x'),
    ('graftabl "437"', b'Parameter value not allowed -  "437"'),
    ('graftabl 437;850', b'Parameter value not allowed -  437;850'),
    ('graftabl 437=850', b'Invalid keyword -  437=850'),
    ('graftabl=437', b'Invalid keyword - =437'),
    ('graftabl /x=y', b'Invalid switch -  /x=y'),
]
PARSER = [
    ('graftabl 865', 0, previous('None') + active(865), b''),
    *((command, 3, active(865) + HELP, error) for command, error in REJECTED),
    ('graftabl /status', 1, active(865), b''),
    ('graftabl 850,', 1, previous(865) + active(850), b''),
    ('graftabl', 1, previous(850) + active(437), b''),
    ('graftabl /sta', 1, active(437), b''),
]


# a colon without a value and an empty positional slot have distinct errors
EDGES = [
    ('graftabl' + tail, 3, active('None') + HELP, error)
    for tail, error in [
        (' /sta:', b'Parameter format not correct -  /sta:'),
        (' /status:', b'Parameter format not correct -  /status:'),
        (' /Sta:/', b'Parameter format not correct -  /Sta:'),
        (' /status:,', b'Parameter format not correct -  /status:'),
        (' /x:', b'Invalid switch -  /x:'),
        ('/sta,', b'Too many parameters - ,'),
        (' 437/sta/sta', b'Too many parameters - /sta'),
        (' 437,/x=1,', b'Too many parameters - /x=1,'),
        (' /sta 437 /sta', b'Too many parameters - 437'),
        (' 437 ,  xxx  ,  860', b'Too many parameters -   xxx  ,'),
        (' 850,,850', b'Too many parameters - ,'),
        (' 437= , ,x', b'Invalid keyword -  437= , ,'),
        (' xyz , 437', b'Parameter value not allowed -  xyz ,'),
        (' ;850', b'Parameter value not allowed -  ;850'),
        (';850', b'Parameter value not allowed - ;850'),
        (',850', b'Too many parameters - 850'),
        (' , /sta', b'Too many parameters -  /sta'),
        (' 437,   860 , 850', b'Too many parameters -    860 ,'),
        (' /x=y,', b'Invalid switch -  /x=y,'),
    ]
]


# the original parser recognizes this blank even in the us release
DOUBLE_BYTE = [
    ('graftabl \x81@850', 0, previous('None') + active(850), b''),
    ('graftabl 437\x81@', 1, previous(850) + active(437), b''),
    ('graftabl \x81@/sta', 1, active(437), b''),
    ('graftabl /sta\x81@', 1, active(437), b''),
    ('graftabl 865\x81@860', 3, active(437) + HELP, b'Too many parameters - 860'),
    ('graftabl \x81@bad', 3, active(437) + HELP, b'Parameter value not allowed -  \x81@bad'),
    ('graftabl 860\x81@,', 1, previous(437) + active(860), b''),
    ('graftabl /sta \x81@850', 3, active(860) + HELP, b'Too many parameters - 850'),
    ('graftabl 863\x81@, \x81@860', 3, active(860) + HELP, b'Too many parameters -  \x81@860'),
    ('graftabl 86\x81@5', 3, active(860) + HELP, b'Parameter value not allowed -  86\x81@'),
    ('graftabl 860\x81@foo\x81@bar', 3, active(860) + HELP, b'Too many parameters - foo\x81@'),
    ('graftabl ,\x81@850', 3, active(860) + HELP, b'Too many parameters - \x81@850'),
    ('graftabl /\x81@sta', 3, active(860) + HELP, b'Invalid switch -  /\x81@'),
    ('graftabl \x81@?', 1, active(860) + HELP, b''),
    ('graftabl \x81@437', 1, previous(860) + active(437), b''),
    ('graftabl \x81@\x81@437\x81@', 1, previous(437), b''),
    ('graftabl 850\x81@/sta', 3, active(437) + HELP, b'Too many parameters - /sta'),
    ('graftabl /sta', 1, active(437), b''),
]


# the parser strips trailing single byte spaces from the diagnostic
BOUNDARIES = [
    ('graftabl ' + tail, 3, active('None') + HELP, message)
    for tail, message in [
        ('bad,\x81@850', b'Parameter value not allowed -  bad,'),
        ('bad\x81@\x81@850', b'Parameter value not allowed -  bad\x81@\x81@'),
        ('bad\x81@  \x81@850', b'Parameter value not allowed -  bad\x81@  \x81@'),
        ('bad \x81@850', b'Parameter value not allowed -  bad \x81@'),
        ('bad \x81@\x81@850', b'Parameter value not allowed -  bad \x81@\x81@'),
        ('bad\x81@  more', b'Parameter value not allowed -  bad\x81@'),
        ('bad\x81@  \x81@,', b'Parameter value not allowed -  bad\x81@  \x81@,'),
        ('/x\x81@\x81@850', b'Invalid switch -  /x\x81@\x81@'),
        ('/x \x81@850', b'Invalid switch -  /x \x81@'),
        ('/x\x81@ \x81@850', b'Invalid switch -  /x\x81@ \x81@'),
        ('860 foo,\x81@850', b'Too many parameters - foo,'),
        ('860 , ,\x81@850', b'Too many parameters -  ,'),
        ('437= ,\x81@850', b'Invalid keyword -  437= ,\x81@'),
        ('437= \x81@850', b'Invalid keyword -  437= \x81@'),
        ('437=\x81@\x81@850', b'Invalid keyword -  437=\x81@\x81@'),
    ]
]


# BUG: these tails can select a nonstandard table and print binary data in dos
REFUSALS = [
    ('graftabl ,', 3, active('None') + HELP, b'Parameter value not allowed -  ,'),
    ('graftabl /sta', 2, active('None'), b''),
    ('graftabl 860', 0, previous('None') + active(860), b''),
    ('graftabl /sta:850', 3, active(860) + HELP, b'Invalid switch -  /sta:850'),
    ('graftabl /status:x', 3, active(860) + HELP, b'Invalid switch -  /status:x'),
    ('graftabl /sta', 1, active(860), b''),
]


if __name__ == '__main__':
    groups = (CASES, PARSER, EDGES, DOUBLE_BYTE, BOUNDARIES)
    for group in groups:
        with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='graftabl-') as name:
            reference.utility_cases(Path(name), 'graftabl', group)
    source = 'MS-DOS 4.00' if reference.REFERENCE.is_file() else 'recorded results'
    print(f'both ports match {source} on {sum(map(len, groups))} graftabl and chcp commands')
    with tempfile.TemporaryDirectory(dir=ROOT / 'bin', prefix='graftabl-') as name:
        reference.utility_cases(Path(name), 'graftabl', REFUSALS, original=False)
    print('both ports preserved the graphics page after rejecting three malformed tails')
