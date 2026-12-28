..
   comment:: SPDX-License-Identifier: MIT
   comment:: Copyright (C) 2025 Advanced Micro Devices, Inc

##############################
Use DCMAC (Ethernet Loopback)
##############################

This guide walks through example ``06_dcmac``, which sends raw Ethernet traffic
between two 200 Gb/s DCMAC (Versal™ Adaptive SoC 600G Channelized Multirate
Ethernet Subsystem) ports and counts the beats received. For background on how
the DCMAC is wired into a SLASH design, see :doc:`/explanation/dcmac`.

Prerequisites
=============

- The SLASH stack is installed, ``vrtd`` is running, and a V80 board is visible
  (``v80-smi list``).
- A V80 with two QSFP56 cages externally wired to DCMAC0 port 0 (``eth_0``) and
  DCMAC1 port 0 (``eth_2``).
- Vivado and Vitis HLS **2025.1** or newer, sourced in your shell.
- A **DCMAC IP license** added to your Vivado license configuration. See
  :ref:`dcmac-license` in the install guide.
- Building from a source checkout, the ``Versal-DCMAC`` submodule, which
  supplies the DCMAC block design and its RTL:

  .. code-block:: bash

     git submodule update --init submodules/Versal-DCMAC

  Linking a design with ``eth_*`` enabled stops with this command if the
  submodule is missing, rather than failing later inside Vivado. Installing
  SLASH from a package (deb/rpm/wheel) needs no submodule: the sources are
  staged into the package when it is built.
- Familiarity with HLS kernel basics.
  See :doc:`/tutorials/user/your-first-kernel`.

Physical Setup
==============

Example 06 forms a loopback **between two ports**: whatever leaves ``eth_0`` must
arrive at ``eth_2``, and vice versa. Connect QSFP cage 0 and QSFP cage 2 with a
single 200 Gb/s cable (a QSFP56 DAC or an AOC/fiber pair). On the V80, **QSFP3 is
the cage closest to the PCIe connector / motherboard**; the cages number outward
from there (QSFP0 is farthest from PCIe).

.. code-block:: text

   traffic_producer_0 ──► eth_0.tx0 ──┐        ┌── eth_2.rx0 ──► traffic_consumer_1
                                      │  cable │
   traffic_consumer_0 ◄── eth_0.rx0 ──┘        └── eth_2.tx0 ◄── traffic_producer_1

.. note::

   A single-port loopback module would also work electrically, but 200 Gb/s
   loopback modules are hard to source. A **switch will not work**: example 06
   emits raw Ethernet with no MAC/IP addressing, so there is nothing for a
   switch to forward. Use a direct cable between the two cages.

.. note::

   The two ports need not be on the same board. Example 06 works equally well
   with one port on one V80 cabled to a port on a second, independent V80; the
   raw Ethernet frames flow point-to-point either way.

Enabling Ethernet in the Linker
===============================

Ports are turned on in the ``[network]`` section of ``config.cfg``. Each
``eth_N=1`` instantiates one DCMAC/QSFP hierarchy. Kernel AXI-Stream ports are
attached to the port's ``tx0`` (transmit) and ``rx0`` (receive) endpoints with
``stream_connect``:

.. code-block:: ini

   [network]
   eth_0=1
   eth_2=1

   [connectivity]
   shell=service
   nk=traffic_producer:2:traffic_producer_0.traffic_producer_1
   nk=traffic_consumer:2:traffic_consumer_0.traffic_consumer_1

   stream_connect=traffic_producer_0.axis_out:eth_0.tx0
   stream_connect=traffic_producer_1.axis_out:eth_2.tx0

   stream_connect=eth_0.rx0:traffic_consumer_0.axis_in
   stream_connect=eth_2.rx0:traffic_consumer_1.axis_in

- ``shell=service`` selects the service shell region that hosts the DCMAC.
- ``eth_N`` is QSFP cage N: ``eth_0`` and ``eth_1`` are the two ports of
  DCMAC0, ``eth_2`` and ``eth_3`` those of DCMAC1
  (see :doc:`/explanation/dcmac`).
- ``tx0`` / ``rx0`` are the MAC's stream endpoints, wired just like any other
  ``stream_connect`` (see :doc:`/howto/chain-streaming-kernels`).

All Four Cages
--------------

``config_4port.cfg`` enables all four cages, ``eth_0`` to ``eth_3``, with a
producer and a consumer on each. Cable cage 0 to cage 2 and cage 1 to cage 3:

.. code-block:: ini

   [network]
   eth_0=1
   eth_1=1
   eth_2=1
   eth_3=1

   [connectivity]
   shell=service
   nk=traffic_producer:4:traffic_producer_0.traffic_producer_1.traffic_producer_2.traffic_producer_3
   nk=traffic_consumer:4:traffic_consumer_0.traffic_consumer_1.traffic_consumer_2.traffic_consumer_3

   stream_connect=traffic_producer_2.axis_out:eth_1.tx0
   stream_connect=traffic_producer_3.axis_out:eth_3.tx0
   stream_connect=eth_1.rx0:traffic_consumer_2.axis_in
   stream_connect=eth_3.rx0:traffic_consumer_3.axis_in
   # ... eth_0 and eth_2 as in config.cfg

Enabling ``eth_1`` or ``eth_3`` runs that DCMAC with both of its ports
(dual mode); the kernel side of each port is the same as for ``eth_0`` and
``eth_2``. Build target ``dcmac4_hw``, and run the host program with ``4`` as
its third argument.

200G and 100G at Runtime
------------------------

With ``dynamic_rate=1`` in ``[network]``, each DCMAC can run its ports at
200GAUI-4 (RS(544) FEC, PAM4) or 100CAUI-4 (100GBASE-SR4 / CR4, NRZ) and switch
between them at runtime:

.. code-block:: ini

   [network]
   eth_0=1
   eth_1=1
   eth_2=1
   eth_3=1
   dynamic_rate=1

``config_4port_dyn.cfg`` is ``config_4port.cfg`` with this line; build target
``dcmac4dyn_hw``. The kernel side does not change: the AXI4-Stream width and
clock stay the same, and at 100G a port accepts a beat every other cycle.

The rate is per DCMAC, not per cage: the DCMAC IP maps the transceiver lanes
only when all of its ports are PAM4 or all NRZ, so ``eth_0`` and ``eth_1`` always
run at the same rate, and so do ``eth_2`` and ``eth_3``. Every DCMAC starts at
200G after the image is loaded. ``vrt::Port::status().speed`` shows the rate a
DCMAC runs at.

Switch from the host program with ``vrt::Device::setSpeed()``
(:doc:`/reference/vrt-api/port`):

.. code-block:: cpp

   vrt::Device device(bdf, "dcmac4dyn_hw.vbin");
   bool up = device.setSpeed(vrt::LinkSpeed::G100);   // every DCMAC, then wait
   for (vrt::Port& port : device.getPorts()) {
       std::cout << "eth_" << port.index() << (port.status().up ? " up" : " down") << "\n";
   }

It writes the port registers in the order the DCMAC needs (the sequence is in
the `Versal-DCMAC README <https://github.com/fpgasystems/Versal-DCMAC>`_,
"Runtime rate"), switches the transceivers through the service layer's control
GPIO and waits for the links. It switches every DCMAC before it waits, because a
cable may join cages of different DCMACs (``eth_1`` to ``eth_3``) that cannot
link until both run the new rate, and it waits only for the ports that had a
link. At 200G the reset controller brings up a port that stays down by itself;
at 100G it does not, so ``setSpeed()`` reruns the DCMAC's reset sequence for a
port still down after the wait. ``vrt::Fec::None`` runs 100G without FEC; the
default, RS(528), is what 100GBASE-SR4 / CR4 partners use.
``vrt::Port::setSpeed()`` switches one DCMAC (both its cages,
``sharesSpeedWith()``) and does not wait.

Example 06 switches before it sends when given ``100`` or ``200`` as its fourth
argument (see `Build and Run`_).

The Kernels
===========

The producer emits ``flits`` beats of 512-bit data onto its stream. It also
takes a ``dest`` argument (a TDEST tag), but example 06 leaves it unused, since
the loopback path and the consumer ignore it:

.. code-block:: cpp

   typedef ap_axiu<512, 1, 1, 3> pkt;

   void traffic_producer(hls::stream<pkt>& axis_out,
                         ap_uint<32> flits, ap_uint<3> dest) {
       #pragma HLS INTERFACE mode=s_axilite port=flits  bundle=control
       #pragma HLS INTERFACE mode=s_axilite port=dest   bundle=control
       #pragma HLS INTERFACE mode=s_axilite port=return bundle=control
       // ... write `flits` beats, set last on the final beat ...
   }

The consumer is **freerunning** (``ap_ctrl_none``): it counts every received
beat into an AXI-Lite-readable ``rx_flits`` register and never stops, so the
host does not start or wait on it:

.. code-block:: cpp

   void traffic_consumer(hls::stream<pkt>& axis_in, ap_uint<32>& rx_flits) {
       #pragma HLS INTERFACE ap_ctrl_none port=return
       // ... increment rx_flits on every beat read from axis_in ...
   }

Host Application
================

The host only drives the two producers: ``traffic_producer_0`` sends 101 flits
and ``traffic_producer_1`` sends 85. The consumers run on their own:

.. code-block:: cpp

   vrt::Device device(bdf, vrtbinFile);
   vrt::Kernel traffic_producer_0(device, "traffic_producer_0");
   vrt::Kernel traffic_producer_1(device, "traffic_producer_1");

   traffic_producer_0.start(101, 0);   // 101 flits; second arg `dest` is unused
   traffic_producer_0.wait();
   traffic_producer_1.start(85, 1);    // 85 flits
   traffic_producer_1.wait();

   device.cleanup();

Build and Run
=============

Source Vivado and Vitis HLS first, then build the HLS kernels and a hardware
vbin:

.. code-block:: bash

   source <path-to-vivado>/settings64.sh
   source <path-to-vitis-hls>/settings64.sh

.. code-block:: bash

   cd examples/06_dcmac
   cmake -B build -S . -G Ninja -DSLASH_USE_REPO=ON
   cmake --build build
   cmake --build build --target hls
   cmake --build build --target dcmac_hw    # or dcmac_emu / dcmac_sim; dcmac4_hw for four cages

.. code-block:: bash

   ./06_dcmac <BDF> dcmac_hw.vbin
   ./06_dcmac <BDF> dcmac4_hw.vbin 4      # all four cages
   ./06_dcmac <BDF> dcmac4dyn_hw.vbin 4 100   # dynamic_rate: switch to 100G first

Replace ``<BDF>`` with your board's address from ``v80-smi list``.

.. tip::

   You do not have to rebuild example 06 to exercise the DCMAC. The default
   image shipped with the service and user regions already contains the
   networking logic, so you can load it and drive the ports directly with the
   low-level Python driver described below.

Verifying the Link
==================

Traffic only flows once both DCMAC links are up. Example 06 prints each port's
link status before it sends and its statistics afterwards (``vrt::Port``). For
IP/UDP bring-up, use the lower-level Python driver shipped with the linker
resources:

.. code-block:: text

   linker/slashkit/resources/dcmac/driver/network_end2end_test.py

It checks ``link_up`` on both ports, reports the per-port statistics counters,
and (with ``--udp``) configures MAC/IP addresses and the socket table before
generating traffic.

Bring-up itself needs no host involvement. Each DCMAC hierarchy contains a
``dcmac_reset_ctrl`` state machine that sequences the GT and core resets out of
the shell reset, so there is no software initialization step to run first, and
a link that stays down points at the cable, the optics or the far end rather
than at a missing step.

Troubleshooting
===============

**"Versal-DCMAC sources not found"** when linking — the submodule is not checked
out. Run the ``git submodule update`` command from the prerequisites.

**Link never comes up** — check that the cable runs between the cages the
configuration enables: cages 0 and 2 for ``config.cfg``, cages 0–2 and 1–3 for
``config_4port.cfg``. Confirm the far end is configured for 200GAUI-4 with
RS(544) FEC, or, with ``dynamic_rate``, for the rate the DCMAC runs at.

**Statistics read back as zero** — confirm the DCMAC control window is reachable
over the BAR: DCMAC0 (``eth_0``, ``eth_1``) at ``0x0203_0200_0000`` and DCMAC1
(``eth_2``, ``eth_3``) at ``0x0203_0300_0000``, 256 KiB each, and that you read
the port block of the cage you mean (:doc:`/explanation/dcmac` lists them). If it is not, the design was linked against a
static shell built without Ethernet support.

Next Steps
==========

- :doc:`/explanation/dcmac`: how the DCMAC is instantiated and where the HDL
  comes from.
- :doc:`/howto/chain-streaming-kernels`: AXI-Stream ``stream_connect`` basics.
