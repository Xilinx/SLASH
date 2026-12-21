..
   comment:: SPDX-License-Identifier: MIT
   comment:: Copyright (C) 2026 Advanced Micro Devices, Inc

##########################
Export the Dataflow Graph
##########################

The linker can export the dataflow graph of a design: the kernel instances,
the streams between them, the network ports, the memories the kernels are
mapped to and, when the kernels are known, the clock, reset and AXI-Lite
control paths. The graph is written in three formats:

- JSON, meant to be imported by an application
- HTML, a block view of the design similar to a Vivado block design, to be
  opened in a browser
- Graphviz DOT, a compact view of the streams and memory mappings only

The graph is built from ``config.cfg`` and, optionally, from the kernels'
``component.xml`` files. No Vivado run is needed, so the graph can be checked
before starting a hardware link.

Export a Graph Without Linking
==============================

The ``graph`` subcommand reads a configuration file and writes the graph. The
format is given by the extension of the output file (``.json``, ``.html`` or
``.dot``), or by ``--format``:

.. code-block:: bash

   python3 -m slashkit graph -c config.cfg \
       -k hls/dma_in/component.xml hls/passthrough/component.xml \
          hls/dma_out/component.xml \
       -o design.html

Passing the kernels' ``component.xml`` files (the same ones given to
``slashkit link -k``) is optional, but it adds most of the information: every
port of every kernel with its type, direction and width, the clock, reset and
control connections, and the memory edges of AXI4 ports that have no ``sp``
line. These ports are mapped to ``MEM`` exactly as during a link, so the
``MEM`` indices match the ``connection`` entries of ``system_map.xml``.
Without kernels, the graph holds only what ``config.cfg`` names: the
instances, the ``stream_connect`` edges, the ``sp`` mappings and the enabled
network ports. Port widths are unknown in that case, and a bare ``MEM`` target
stays unresolved.

``--clock-hz`` records the same user clock that ``slashkit link --clock-hz``
would. The command creates no build directory and does not touch an existing
one.

Graph Written by a Link
=======================

Every ``slashkit link`` run (emulation, simulation and hardware) writes
``dataflow.json``, ``dataflow.html`` and ``dataflow.dot`` into the build
directory ``<out>.vbin.prj``, next to ``system_map.xml``. They are written
right after the Tcl scripts and ``system_map.xml`` are generated and before
any tool is started, so they are available even if the link fails later. In
this case the control connections also carry the kernels' AXI-Lite base
addresses, read from ``system_map.xml``. The files are not packed into the
``.vbin``.

The Block View
==============

Open the ``.html`` file in a browser. The page draws one block per kernel
instance, with its input (slave) ports on the left side and its output
(master) ports on the right side, in the order used by Vivado: interfaces
first, then clocks, resets and interrupts. On the left of the design are the
shell blocks: the user clock, the user reset and the host's AXI-Lite control
path. Network ports (``eth_0``, ``eth_2``) and memories are blocks as well.
Wires are colored by type (stream, memory, control, clock, reset), and
hovering a wire or a port shows its details, such as the width, the memory
mapping or the base address. The mouse wheel zooms, dragging pans, and the
buttons fit the design to the window or save it as an SVG file.

The layout is computed in the browser by elkjs, the JavaScript version of the
Eclipse Layout Kernel (ELK), which places the blocks in columns and routes the
wires orthogonally. elkjs is not shipped with slashkit; the page loads a
pinned version from ``cdn.jsdelivr.net``, checked by its hash, so the browser
needs internet access to draw the design. Without it the page shows an error
message, and the graph is still available in ``dataflow.json``.

The DOT View
============

The DOT file shows only the streams and the memory mappings, which makes it
easier to read for large designs. Render it with Graphviz:

.. code-block:: bash

   dot -Tsvg design.dot -o design.svg

Kernels are boxes with their connected input ports on the left and their
output ports on the right. Network ports are rounded boxes and memories are
cylinders. Stream edges are solid, whereas memory edges are dashed, and edge
labels give the data width in bits, when it is known.

JSON Format
===========

The top-level object has the following fields:

- ``format``: always ``"slash-dataflow"``
- ``version``: the format version, currently ``1``
- ``shell``: ``"compute"`` or ``"service"``
- ``clock_hz``: the requested user clock, the value ``system_map.xml``
  records before the link applies any timing cap
- ``nodes``: list of nodes
- ``edges``: list of edges

Each node has an ``id`` (unique in the graph) and a ``kind``. Nodes with ports
list them in ``ports`` as ``{"name", "bus", "width", "direction"}``, where
``bus`` is one of ``axis``, ``axi4full``, ``axilite``, ``clock``, ``reset``
and ``interrupt``, and ``direction`` is ``in``, ``out`` or ``null`` when
unknown. The node kinds are:

- ``kernel``: a kernel instance. ``kernel`` is the kernel type, and
  ``clock_hz`` and ``slr`` are the values from ``[clock]`` and
  ``[floorplan]`` (``null`` when not set).
- ``clock``, ``reset`` and ``control``: the shell side of the kernels, with
  the ids ``user_clk``, ``user_rst`` and ``host_ctrl``. They are present only
  when the kernels' ``component.xml`` files are given. The clock node also
  has ``clock_hz``.
- ``network``: a network port ``eth_<i>``, with the lanes used as ports.
  ``enabled`` is ``false`` when a stream names a port that is not enabled in
  ``[network]``.
- ``memory``: a memory target such as ``HBM2``, ``DDR3``, ``MEM0`` or
  ``VIRT1``, with ``domain`` and ``index`` (``null`` for an unresolved bare
  ``MEM``).
- ``host``: the host. A ``HOST`` memory target has ``domain`` set to
  ``"HOST"``; a ``cips*.qdma_<n>`` stream endpoint (used only by the
  emulation flow) has ports instead.
- ``unknown``: an instance named by a ``stream_connect`` or ``sp`` line but
  not declared by ``nk``.

Each edge has a ``kind``, a source ``src`` and ``src_port``, and a
destination ``dst``:

- ``stream`` edges also have ``dst_port`` and ``width``. If the two ports have
  different widths, ``width`` is the source width and ``dst_width`` is added.
- ``memory`` edges go from a kernel port to a memory or host node. ``width``
  is the data width of the port, and ``mapping`` is ``explicit`` for an ``sp``
  line or ``default`` for a port the linker mapped to ``MEM``.
- ``clock``, ``reset`` and ``control`` edges go from a shell node to a kernel
  port named by ``dst_port``. ``control`` edges also have ``base_addr``, the
  kernel's AXI-Lite base address as a hexadecimal string, or ``null`` when it
  is not known (outside a link, or for a kernel with more than one AXI-Lite
  port).

Node ids of kernels are the instance names used by ``system_map.xml`` and by
VRT, and memory node ids use the same target names as the ``connection``
entries of ``system_map.xml``. An application can therefore join the graph
with the metadata of a loaded ``.vbin``.

Limits
======

The graph shows only what the configuration and the kernels describe. Logic
wired by a ``pre_synth`` Tcl script (for example the UDP stack of
``examples/07_udp``) does not appear, and neither do the blocks the linker
adds between the shell and the kernels (SmartConnects, register slices, NoC
connections) or the internals of the service layer. Kernel interrupts are not
connected by the linker and are shown as unconnected ports. Problems in the
configuration, such as a stream to an unknown instance or to a disabled
network port, are logged as warnings and marked in the graph, whereas a
hardware link still rejects them.
