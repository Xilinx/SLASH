# ##################################################################################################
#  The MIT License (MIT)
#  Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
#
#  Permission is hereby granted, free of charge, to any person obtaining a copy of this software
#  and associated documentation files (the "Software"), to deal in the Software without restriction,
#  including without limitation the rights to use, copy, modify, merge, publish, distribute,
#  sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
#  furnished to do so, subject to the following conditions:
#
#  The above copyright notice and this permission notice shall be included in all copies or
#  substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
# NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
# DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
# ##################################################################################################
"""Make s_axi of component.xml a transparent bridge to m_axi.

ipx::package_project gives the AXI slave its own memory map and the master its own address space,
which would make this IP an address endpoint. It forwards addresses unchanged, like the register
slice it replaces, so the HBM segments must stay visible through it.
"""

import re
import sys
from pathlib import Path

p = Path(sys.argv[1])
s = p.read_text()
s, n_s = re.subn(r'(<spirit:name>s_axi</spirit:name>.*?)<spirit:slave>\s*'
                 r'<spirit:memoryMapRef spirit:memoryMapRef="s_axi"/>\s*</spirit:slave>',
                 r'\1<spirit:slave>\n        <spirit:bridge spirit:masterRef="m_axi" spirit:opaque="false"/>\n      </spirit:slave>',
                 s, flags=re.S)
s, n_m = re.subn(r'<spirit:master>\s*<spirit:addressSpaceRef spirit:addressSpaceRef="m_axi"/>'
                 r'\s*</spirit:master>', '<spirit:master/>', s)
s = re.sub(r'\s*<spirit:memoryMap>\s*<spirit:name>s_axi</spirit:name>.*?</spirit:memoryMap>', '', s, flags=re.S)
s = re.sub(r'\s*<spirit:addressSpace>\s*<spirit:name>m_axi</spirit:name>.*?</spirit:addressSpace>', '', s, flags=re.S)
s = re.sub(r'\s*<spirit:memoryMaps>\s*</spirit:memoryMaps>', '', s)
s = re.sub(r'\s*<spirit:addressSpaces>\s*</spirit:addressSpaces>', '', s)
p.write_text(s)
print(f"bridged {n_s} slave, {n_m} master")
if n_s != 1 or n_m != 1:
    sys.exit("fix_bridge: expected one s_axi slave and one m_axi master")
