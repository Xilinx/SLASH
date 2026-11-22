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

"""Make every sNN_axi slave of component.xml a transparent bridge to mNN_axi.

ipx::package_project gives each AXI slave its own memory map and each master its own address
space, which would make the strip an address endpoint in the block design. The strip forwards
addresses unchanged, like the dfx_decoupler it replaces, so the HBM segments must stay visible to
the user region's masters through it.
"""

import re
import sys
from pathlib import Path

p = Path(sys.argv[1] if len(sys.argv) > 1 else
         Path(__file__).resolve().parent.parent / "component.xml")
s = p.read_text()

s, n_s = re.subn(r'(<spirit:name>s(\d\d)_axi</spirit:name>.*?)<spirit:slave>\s*'
                 r'<spirit:memoryMapRef spirit:memoryMapRef="s\d\d_axi"/>\s*</spirit:slave>',
                 lambda m: (m.group(1) + '<spirit:slave>\n        <spirit:bridge spirit:masterRef='
                            f'"m{m.group(2)}_axi" spirit:opaque="false"/>\n      </spirit:slave>'),
                 s, flags=re.S)
s, n_m = re.subn(r'<spirit:master>\s*<spirit:addressSpaceRef spirit:addressSpaceRef="m\d\d_axi"/>'
                 r'\s*</spirit:master>', '<spirit:master/>', s)
# drop the memory maps / address spaces that belonged to the bridged interfaces
s = re.sub(r'\s*<spirit:memoryMap>\s*<spirit:name>s\d\d_axi</spirit:name>.*?</spirit:memoryMap>',
           '', s, flags=re.S)
s = re.sub(r'\s*<spirit:addressSpace>\s*<spirit:name>m\d\d_axi</spirit:name>.*?</spirit:addressSpace>',
           '', s, flags=re.S)
s = re.sub(r'\s*<spirit:memoryMaps>\s*</spirit:memoryMaps>', '', s)
s = re.sub(r'\s*<spirit:addressSpaces>\s*</spirit:addressSpaces>', '', s)
p.write_text(s)
print(f"bridged {n_s} slaves, {n_m} masters")
