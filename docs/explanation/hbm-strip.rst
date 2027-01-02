..
   comment:: SPDX-License-Identifier: MIT
   comment:: Copyright (C) 2026 Advanced Micro Devices, Inc

###############
HBM Strip
###############

Both shells connect the user region to the 64 HBM pseudo-channels through a static *HBM strip*:
one block of shell logic that sits in a band of slice rows directly below the HBM NMUs.
This page explains why the strip exists, how the HBM path is clocked, what each strip port does,
and the floorplan and timing rules that come with it.

Why a static strip
==================

Each HBM pseudo-channel is reached through an ``NOC_NMU_HBM2E`` that accepts at most 256-bit
AXI. One pseudo-channel delivers 12.8 GB/s, so the full HBM bandwidth is 64 × 12.8 GB/s =
819.2 GB/s. A 256-bit port reaches 12.8 GB/s only at 400 MHz or more.

Before the strip, the HBM ports were 256 bits wide on a fixed 360 MHz clock (333 MHz in the
service shell), and the clock-domain crossing and register slices for that clock sat inside the
user region, which drove the NMU pins directly. Two things followed:

* bandwidth was capped at 64 × 256 bit × 360 MHz = 737 GB/s;
* every user design had timing paths on a clock the linker cannot scale. When one of them
  failed, the linker's frequency search could not fix it by lowering the user clock, and the
  design failed timing outright.

Why the boundary is 256 bits on its own clock
=============================================

All the HBM traffic has to cross the horizontal line just below the HBM row, and what a line of
wires carries is its width times its clock. Full bandwidth in both directions at 256 bits and
400 MHz needs about 43,000 signals across that line, which is what the 360 MHz shell already
routed. Crossing it on the user clock instead needs a 512-bit boundary (512 bits at 200 MHz carry
12.8 GB/s), and about 77,000 signals: a trial build of that layout failed routing with global
congestion level 7 over the strip and the 80 rows below it. Any wide, slow boundary at the HBM
edge has the same problem, wherever the strip sits.

So the HBM path has three clocks:

user clock (scalable)
   The kernels. Their HBM ports may be any width; the linker converts them.
boundary clock (scalable, 450 MHz nominal)
   The 256-bit link from the user region to the strip. In the compute shell it is the second
   clock wizard (``clk_wizard_service``, BAR4 + 0x10000), which the compute shell had no other use
   for; it enters the user region as ``static_region_clk``.
HBM clock (fixed, 450 MHz)
   The NMU side of the strip, from a DPLL in SLR2 next to the HBM.

The clock crossing is therefore split. The crossing from the user clock to the boundary clock,
and the RM side of the boundary (``hbm_strip_bnd``), are in the user region; the crossing from the boundary
clock to the HBM clock, the terminator and every NMU pin are in the static strip, closed once when
the shell is built. A user region cannot change the static timing, and every path it has is on
one of two scalable clocks: when it misses the boundary clock, the linker records a lower
boundary frequency instead of failing the design (see `Clocking`_). The price is bandwidth, not
correctness: a user region that closes the boundary clock below 400 MHz gets 32 B × f per HBM
port instead of 12.8 GB/s.

Port datapath
=============

::

   kernel ─► SmartConnect ─► hbm_strip_bnd ═══ 256-bit, boundary clock ═══► strip ─► NMU
   (user clock, any width)   (boundary clock)                               (HBM clock)
            └──── user region: CDC and width conversion ────┘

User region
   The linker's ``hbm_ctx`` gives every HBM port a two-clock SmartConnect (asynchronous clock
   crossing and width conversion to 256 bits) followed by ``hbm_strip_bnd``, the RM side of the
   boundary, on the boundary clock. The default RM has the same structure (``hbm_sc_xx``,
   ``hbm_bnd_xx``).

   ``hbm_strip_bnd`` exists because every crossing of the boundary has to be flop to flop with
   a small fanout at both ends. An AXI register slice does not give that: in every mode its
   output ready drives the load enable of all 288 payload bits, so the strip's ready flop would
   fan out to 288 flip-flops across the boundary. Instead:

   * AW, AR and W (towards the strip) go through a two-slot buffer. Data is written into the
     slot the write pointer selects and the output is selected by a read-pointer register, so
     the strip's ready reaches only the pointer and count registers;
   * B and R (from the strip) are captured into registers with no logic in front and then go
     into a four-entry distributed-RAM FIFO. Its ready is a register computed as if a beat
     were already in flight, so it never depends on the strip's valid in the same cycle.

   The cells are placed in a hard pblock in the 40 rows directly below the strip band (see
   `Floorplan`_).

Strip, boundary side (boundary clock)
   Accepts AW, W and AR and returns B and R at 256 bits; sanitises AW and AR (see
   `Boundary contract`_); applies BLOCK (accept no new AW/AR) and FORCE (ignore the user region
   and drop its responses).

Strip, clock crossing
   Five 32-entry asynchronous FIFOs in distributed RAM per port: AW, AR, W (288 bits), B and R
   (259 bits). The RAM is written at the write pointer on every cycle the FIFO is not full, so
   data goes straight to the RAM inputs and only the pointer increment depends on the handshake.
   Pointers cross through ``xpm_cdc_gray``. An entry is read only after its pointer has crossed,
   so the RAM-to-register paths carry a datapath-only maximum delay rather than a synchronous
   timing check.

Strip, HBM side (HBM clock)
   * AW, AR and W leave the strip from single output registers loaded straight from the FIFO
     RAM. Every action an NMU ready triggers is written as ``a || (b && ready)`` with ``a`` and
     ``b`` from registers, so a ready pin reaches the register enables through one LUT;
   * the strip records the length of every AW it gives the NMU and generates WLAST itself, so
     the NMU only ever sees complete, well-formed write bursts, whatever arrives from the user
     region;
   * B and R are captured from the NMU pins into registers with no logic in front.

Strip, resets
   Every port has its own synchroniser (``hbm_strip_sync``): both resets (boundary side and
   HBM side), the boundary clock's lock and the BLOCK, FORCE and FIFO_RST controls enter it
   through ``xpm_cdc_array_single``. The path from each shell reset block to the 64 ports is
   therefore not a single-cycle path, and the reset blocks can sit in one place at the end of
   the band.

In simulation each port sustains 12.8 GB/s for reads and writes at a 400 MHz boundary clock with
the HBM clock at 400, 425 or 450 MHz, with and without ``hbm_strip_bnd`` in front of it.

Boundary contract
=================

The user side of every HBM port follows these rules:

* 256-bit AXI4, no AXI IDs, 40-bit addresses;
* AxSIZE above 5 is sent to the NMU as 5;
* a reserved AxBURST, a WRAP burst whose length is not 2, 4, 8 or 16 beats, and a FIXED burst
  longer than 16 beats are sent as INCR;
* WLAST from the user region is ignored.

Whatever a user region drives, including a half-loaded one, the NMU only sees legal AXI4 bursts
with the right number of write beats.

Quiesce and terminate
=====================

The strip has a control register block on the AXI-Lite management path at ``0x0204_0003_0000``
(BAR4 + 0x30000):

=========== ======= ====================================================
Offset      Access  Contents
=========== ======= ====================================================
0x00 CTRL   rw      bit 0 BLOCK: no new AW/AR from the user region; W, B
                    and R still flow. bit 1 FORCE: ignore the user region
                    and terminate what the NMUs hold. bit 2 FIFO_RST:
                    reset the CDC FIFOs and the boundary side (set only
                    with FORCE). bit 3 RGN_RST: hold the user region in
                    reset
0x04 STATUS ro      bit 0 all ports drained on the boundary side, bit 1
                    all drained on the HBM side, bit 2 all forced, bit 3
                    HBM clock locked, bit 4 boundary clock locked, bit 5
                    the user region's own NoC ports drained, bit 6 some
                    port stalled
0x08 ID     ro      ``0x48425354``
0x0C CONFIG ro      bits 7:0 ports, 15:8 boundary bytes per beat, 23:16
                    NMU bytes per beat, 31:24 register set (1: RGN_RST,
                    bits 5 and 6 of STATUS, 0x28/0x2C)
0x10, 0x14  ro      boundary side drained, ports 0–31 and 32–63
0x18, 0x1C  ro      HBM side drained, ports 0–31 and 32–63
0x20, 0x24  ro      HBM side forced, ports 0–31 and 32–63
0x28, 0x2C  ro      HBM side stalled, ports 0–31 and 32–63
=========== ======= ====================================================

Under FORCE the HBM side stops issuing AW and AR, fills the W beats it still owes the NMU with
WSTRB = 0, and accepts and drops every B and R. It reports *drained* when no transaction is left
in the NMU. Because the terminator runs on the fixed HBM clock, it works even while the boundary
clock is stopped or being retuned; losing lock on the boundary clock forces the HBM side by
itself.

``vrtd`` runs this sequence around every partial load and every change of the user or boundary
clock:

#. set BLOCK and wait (up to 100 ms) until every port reports the boundary side drained; if the
   user region does not return its responses, carry on: FORCE does not need it. A strip that is
   already forced skips this step, so it is never unforced on the way;
#. set FORCE and wait until every port reports the HBM side drained and, with register set 1,
   until the user region's own NoC ports report drained (see `The user region's own NoC ports`_);
#. set FIFO_RST;
#. load the partial image, or retune the clock;
#. after a clock change, pulse RGN_RST (register set 1): BLOCK does not hold back W, so FIFO_RST may
   have dropped write data of a running kernel. Kernels start over;
#. clear FIFO_RST, then FORCE and BLOCK.

The strip is released only when the load succeeded and the NMUs drained. After a failed or
partial load it stays forced, so whatever was loaded stays disconnected from the NMUs until the
next successful load. ``vrtd`` keeps that per device: from the moment a design write is submitted
until it completes successfully, the region is untrusted, and a clock change or a region reset
quiesces the strip but does not release it. A clock change requested while a design write is in
progress is refused (BUSY), as a region reset is. The flag is not persisted, but the strip's
control register is: when ``vrtd`` opens a device (at start-up, or after a PCIe rescan) whose
strip is forced, it treats the region as untrusted, so the strip stays forced until the next
successful load. On a shell without a strip (the service shell, older compute shells) the ID
register does not match and ``vrtd`` skips the sequence.

``vrtd`` is the only owner of this sequence. A partial loaded any other way (over JTAG, from the
Vivado Hardware Manager) must be wrapped in it by whoever loads it: without it, a partial loaded
over JTAG onto a running shell left every port of the strip holding transactions that never
completed (STATUS ``0x18`` before any kernel had run), since while the region was reconfigured
the strip took whatever its half-configured outputs drove. Versal gives the fabric no signal that
a region is being reconfigured, so the strip cannot do this by itself.

The user region's own NoC ports
-------------------------------

The HBM ports are not the only way a kernel reaches the NoC: DDR, host memory and the virtual
ports go through NoC NMUs inside the user region. A kernel that stops taking its read data, or
stops sending the write data it owes, leaves such an NMU busy, and the NoC shutdown at the start
of the next partial image then waits for it until the load fails. So every kernel AXI4 master
that does not go to HBM reaches the NoC through a guard (``amd.com:slash:noc_guard``, in the user
region, on the kernel's clock) with the same contract as the strip's HBM side:

* a W beat goes out only for an AW already handed to the NoC, and WLAST comes from the AW
  lengths, so the NMU never holds write data it has no address for;
* BLOCK: no new AW or AR (one already presented stays presented until taken);
* FORCE: the W beats still owed go out with WSTRB = 0, and every B and R is accepted and dropped;
* *drained*: nothing left in the port.

The strip's BLOCK and FORCE reach the guards as the region's ``user_block`` and ``user_force``
inputs, and the AND of every guard's *drained* comes back as ``user_drained`` (STATUS bit 5). The
linker puts a guard on every such kernel port; the default RM has them on its DDR and host
kernels. HBM ports need none.

Region reset and stall detection
--------------------------------

RGN_RST holds the user region in reset (it drives the region's reset block,
``proc_sys_reset_0``). ``vrtd`` resets a region on request (``VRTD_REQ_REGION_OP``, RESET;
``vrt::Device::resetRegion()``) and after a clock change: quiesce as above, RGN_RST for 1 ms,
release (not after a design write that did not complete: the strip then stays forced). Kernels
start over; the loaded design stays loaded. This recovers a region whose kernels hung with
transactions in flight without loading it again.

A port is *stalled* when its NMU holds transactions and none of AW, AR, B or R has moved for
2^25 HBM clock cycles (about 75 ms), typically behind a kernel that stopped taking its
responses. The flag is only reported (STATUS bit 6, 0x28/0x2C; ``VRTD_REQ_REGION_OP``, STATUS;
``vrt::Device::getStalledHbmPorts()``); what to do about it is the host's decision.

Clocking
========

The HBM clock comes from a DPLL in SLR2 (``DPLL_X0Y18``) at 450 MHz; SLR2 has no MMCM. Its output
drives a global buffer for the strip's HBM side and the NMUs.

The boundary clock comes from a clock wizard at 450 MHz nominal, and the strip's boundary side is
closed at that frequency when the shell is built. In the compute shell it is ``clk_wizard_service``
(BAR4 + 0x10000), which the compute shell otherwise does not use; in the service shell, whose
service wizard runs the service layer, it is a wizard of its own, ``clk_wizard_bnd`` (BAR4 +
0x40000). ``vrtd`` resolves which one from the shell's build ID (``VRTD_CLOCK_REGION_BOUNDARY``). A user region is implemented against
the same 450 MHz, without overriding the clock at the region boundary: an override at a different
period would leave the static and region ends of the 40,000 boundary signals on two clocks of
different periods, and Vivado would time them against their beat frequency. After the region is
routed, the linker reads the worst setup slack of each clock that enters it:

* the user clock is capped from the user clock's own slack (not the design WNS, so a miss on the
  boundary clock cannot lower the user clock);
* the boundary clock frequency is the nominal one, lowered when its slack is negative, and is
  recorded as ``BoundaryClockFrequency`` in ``system_map.xml``. VRT programs the boundary clock
  wizard to it at load, never above it. The linker records it only for a static shell that has
  the strip (its default RM ends the HBM ports in ``hbm_strip_bnd``). Below 400 MHz the linker warns that each HBM port gets
  32 B × f instead of 12.8 GB/s.

All three clocks derive from ``pl3_ref_clk``, so Vivado treats them as related clocks. Every path
between them must be covered by a synchroniser (``xpm_cdc_*``), by the strip's datapath-only
constraint on its FIFO RAMs, or by the SmartConnect's own clock-crossing constraints; otherwise
Vivado times it as a synchronous path with a sub-nanosecond requirement.

Floorplan
=========

The HBM NMUs sit along the top edge of SLR2. The strip occupies the slice rows directly below them
(``SLICE_X16Y860:SLICE_X379Y903``, a hard pblock), and ``pblock_slash`` gives up that band for
every site type.

Three more hard pblocks hold the logic that has to sit next to the strip:

``pblock_hbm_bnd_rm`` (``SLICE_X28Y820:SLICE_X351Y859``, inside ``pblock_slash``)
   The default RM's ``hbm_bnd_xx`` cells. The linker puts the ``hbm_bnd`` cells of a user design
   in the same rows (``pblock_hbm_bnd_user``).
``pblock_rst_bnd`` (``SLICE_X352Y836:SLICE_X379Y847``)
   The boundary-clock reset blocks in ``clk_rst_shell``.
``pblock_rst_hbm`` (``SLICE_X352Y848:SLICE_X379Y859``)
   The HBM-clock reset block.

The two reset pblocks are in the static columns to the right of ``pblock_slash``, in the same
clock region as the strip's right end.

Rules from the trial builds:

* **The HBM-facing user logic must stay in SLR2.** The SLR1/SLR2 boundary has 18,870 SLLs. If the
  placer's first SLR partition puts the logic behind several ports in SLR1, placement fails. The
  shell constraints set ``USER_SLR_ASSIGNMENT SLR2`` on the default RM's HBM kernels and their
  interconnect, and the linker does the same for every user design: each kernel instance with a
  port on ``HBM<n>`` and its ``hbm_sc_*`` interconnect (``floorplan.xdc``). The assignment is
  soft; an instance pinned with ``slr=`` in ``[floorplan]`` keeps its pin (see
  :doc:`/howto/floorplan-kernels`).
* **The strip has to fit its band with margin.** A hard pblock that is too full is not an error:
  the placer silently spreads the excess outside it. An early strip with skid buffers on the NMU
  side needed 195k flip-flops in a band of 256k and ended up partly outside the band.
* **The boundary must be narrow and fast** (see `Why the boundary is 256 bits on its own clock`_).
* **Every boundary signal must be flop to flop, with both ends close to the band.** With
  register slices on the RM side, the RM's ready reaching the strip's counters through logic,
  and the RM cells placed 40 to 70 rows below the band, the boundary clock closed at about
  380 MHz.

Implementation results
======================

Compute shell with the default RM (64 ``hbm_bandwidth`` kernels), Vivado 2025.1, boundary clock
at 450 MHz:

==================================== ==============================================
Worst setup slack, HBM clock         +0.008 ns (inside the strip)
Worst setup slack, boundary clock    0.000 ns (inside the RM, SmartConnect to
                                     ``hbm_strip_bnd``)
Worst setup slack, user clock        +0.104 ns
Worst hold slack                     +0.007 ns
Into an NMU pin / out of an NMU pin  +0.112 ns / +0.013 ns
Strip band utilisation               46,146 LUTs (36 %, of which 25,218 LUTRAM),
                                     116,718 flip-flops (46 %)
``hbm_strip_bnd`` (64 ports)         91,087 cells, all in rows 820–859
Routing                              all nets routed, no overlaps
==================================== ==============================================

The boundary clock closes at its nominal 450 MHz, so every HBM port runs at 12.8 GB/s. The
placer's final congestion estimate is level 6 over the strip band, and the design still routes
without overlaps.
