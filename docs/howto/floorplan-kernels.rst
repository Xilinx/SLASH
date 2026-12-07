..
   comment:: SPDX-License-Identifier: MIT
   comment:: Copyright (C) 2026 Advanced Micro Devices, Inc

#################################
Place Kernels in a Specific SLR
#################################

This guide explains how to constrain kernel instances to a super logic region
(SLR) of the V80 and how the linker assigns ``MEM`` ports to constrained
instances.

Prerequisites
=============

- The SLASH stack is installed.
- Familiarity with the linker configuration file.
  See :doc:`/tutorials/user/your-first-kernel`.

Overview
========

The V80 contains three SLRs, and the user region of each shell spans more than
one of them. Without constraints, Vivado places kernel instances anywhere in the
user region. The ``[floorplan]`` section of ``config.cfg`` restricts an instance
to the part of the user region that lies in a given SLR.

Constraining Instances to an SLR
================================

Each ``slr=`` entry assigns one or more instances to an SLR. Instance names are
separated by commas, dots, or spaces, as in ``nk=``:

.. code-block:: ini

   [connectivity]
   nk=perf:3:perf_0.perf_1.perf_2

   [floorplan]
   slr=perf_0,perf_1:SLR1
   slr=perf_2:SLR0

The valid SLRs depend on the shell:

.. list-table::
   :header-rows: 1

   * - Shell
     - Valid SLRs
   * - ``compute``
     - ``SLR0``, ``SLR1``, ``SLR2``
   * - ``service``
     - ``SLR1``, ``SLR2``

The linker rejects an unknown instance, an SLR that is not valid for the shell,
and an instance assigned to more than one SLR.

In the service shell, the user region does not extend into SLR0, and its SLR1
portion is a narrow strip along the SLR2 boundary. Instances constrained to
``SLR1`` on the service shell must therefore be small.

Implementation Behavior
=======================

For each SLR in use, the linker creates a hard pblock nested in the user-region
pblock and covering only the part of the user region in that SLR. The pblock
contains:

- the constrained kernel instances, and
- the reset register that drives those instances.

The interconnect that the linker generates around kernel ports, such as
SmartConnects and width or clock converters, is not constrained, except for the
HBM path described in the next section.

HBM Kernels Are Placed in SLR2
==============================

The linker places the logic behind the ``HBM`` ports in SLR2 without being
asked, even when ``config.cfg`` has no ``[floorplan]`` section:

- Every kernel instance with at least one port connected to an ``HBM`` port
  (``sp=<instance>.<port>:HBM<n>``) gets ``USER_SLR_ASSIGNMENT SLR2``, together
  with the per-port interconnect the linker adds behind each ``HBM`` port
  (``hbm_sc_*``).
- The boundary register of each ``HBM`` port (``hbm_strip_bnd``) goes into a
  hard pblock, ``pblock_hbm_bnd_user``, in the 40 rows of the user region right
  under the HBM strip, at the top of SLR2 (see :doc:`/explanation/hbm-strip`).

``USER_SLR_ASSIGNMENT`` is a soft constraint. It steers Vivado's first SLR
partitioning of the design, but it is not a pblock: the placer can still put
individual cells of the kernel in SLR1 when SLR2 is full. A kernel that also
uses ``MEM``, ``DDR`` or host ports is still placed in SLR2 as a whole; it
reaches those through the NoC from there.

The reason is the SLR1/SLR2 boundary. The HBM NMUs and the strip sit along the
top edge of SLR2, and the 64 ``HBM`` ports are 256 bits wide in each direction.
If the placer puts the logic behind many ports in SLR1, their boundaries need
more SLR crossings (super long lines, SLLs) than the 18,870 the boundary has,
and placement fails.

What this means for a design:

- SLR2 holds the HBM kernels first. A design with many large HBM kernels can
  fill it; Vivado then spills cells into SLR1 and the timing of the paths that
  cross gets worse. Keep HBM kernels small, or move the logic that does not
  touch HBM into separate kernels.
- An instance pinned with ``slr=`` in ``[floorplan]`` keeps its pin and gets
  no ``USER_SLR_ASSIGNMENT``. Its ``hbm_sc_*`` interconnect still goes to SLR2,
  so pinning an HBM kernel away from SLR2 makes its HBM traffic cross the SLR
  boundary.

The constraints are written to ``floorplan.xdc`` in the link's build directory.

``MEM`` Port Assignment
=======================

Each shell provides eight ``MEM`` ports, ``MEM0`` to ``MEM7``. Each port has a
fixed location in one SLR:

.. list-table::
   :header-rows: 1

   * - Shell
     - SLR0
     - SLR1
     - SLR2
   * - ``compute``
     - ``MEM0`` to ``MEM2``
     - ``MEM3`` to ``MEM6``
     - ``MEM7``
   * - ``service``
     - None
     - ``MEM0``, ``MEM1``
     - ``MEM2`` to ``MEM7``

The linker assigns a port to each AXI interface that targets ``MEM`` in the
following order of precedence:

1. An explicit index, ``sp=<instance>.<port>:MEM<i>``, selects port ``i``. If
   the instance is constrained to a different SLR, the linker issues a warning
   and keeps port ``i``.
2. For an instance constrained to an SLR, an unindexed ``MEM`` is assigned
   round-robin among the ``MEM`` ports in that SLR.
3. Any other unindexed ``MEM`` is assigned round-robin among all eight ports.

The linker reads the ``MEM`` port locations from the installed static shell.
Static shells built before these locations were fixed do not provide them. With
such a shell, the linker issues a warning and applies rule 3 to constrained
instances; the SLR pblocks are still applied.

Choosing Between ``HBM`` and ``MEM`` Ports
==========================================

The ``HBM0`` to ``HBM63`` ports connect along the HBM edge at the top of SLR2
and provide the highest bandwidth. Instances that use them are placed in SLR2 by
the linker (see `HBM Kernels Are Placed in SLR2`_). ``MEM`` ports provide lower bandwidth, but reach HBM and DDR
from every SLR in the user region.
