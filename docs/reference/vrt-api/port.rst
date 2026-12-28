..
   comment:: SPDX-License-Identifier: MIT
   comment:: Copyright (C) 2026 Advanced Micro Devices, Inc

##############
vrt::Port
##############

An Ethernet port (QSFP cage ``eth_N``) of a design linked with ``[network]
eth_N=1``, from ``vrt::Device::getPort()`` or ``getPorts()``. Defined in
``vrt/port.hpp``.

``system_map.xml`` lists only which cages the design has and whether its
DCMACs can switch rate (``<Ethernet enabled=".." dynamic_rate="..">``); the
DCMAC registers are at fixed service-layer addresses
(:doc:`/explanation/bar-address-map`). When the design has no Ethernet port,
and on emulation and simulation, ``getPort()`` throws ``std::runtime_error``
("not supported on this platform") and ``getPorts()`` returns no ports.
``setSpeed()`` throws the same way for a design linked without
``dynamic_rate=1``.

.. code-block:: cpp

   vrt::Device device(bdf, "dcmac4dyn_hw.vbin");
   bool up = device.setSpeed(vrt::LinkSpeed::G100);   // every DCMAC, then wait for the links
   vrt::Port port = device.getPort(1);                // eth_1
   vrt::LinkStatus s = port.status();                 // s.up, s.speed, faults, raw registers
   vrt::PortStats st = port.stats();                  // frames since the previous call
   port.setSpeed(vrt::LinkSpeed::G200);               // DCMAC0 only (eth_0 too); no wait
   port.waitUp();                                     // once the peer runs 200G as well

``Device::setSpeed()`` switches every DCMAC before it waits, since a cable may
join cages of different DCMACs, and waits only for the ports that had a link;
at 100G it reruns the reset sequence of a DCMAC whose port stays down.

.. doxygenclass:: vrt::Port
   :project: VRT
   :members:

.. doxygenenum:: vrt::LinkSpeed
   :project: VRT

.. doxygenenum:: vrt::Fec
   :project: VRT

.. doxygenstruct:: vrt::LinkStatus
   :project: VRT
   :members:

.. doxygenstruct:: vrt::PortStats
   :project: VRT
   :members:
