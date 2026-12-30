/**
 * The MIT License (MIT)
 * Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy of this software
 * and associated documentation files (the "Software"), to deal in the Software without restriction,
 * including without limitation the rights to use, copy, modify, merge, publish, distribute,
 * sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all copies or
 * substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
 * NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
 * NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
 * DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
 */

#include <stdexcept>
#include <vrt/network/dcmac_control.hpp>
#include <vrt/port.hpp>

namespace vrt {

Port::Port(std::shared_ptr<network::DcmacControl> control, uint32_t eth)
    : control(std::move(control)), eth(eth) {
    if (!this->control) {
        throw std::invalid_argument("Port: no DCMAC control");
    }
    this->control->cage(eth);  // throws for a cage the design does not have
}

LinkStatus Port::status() { return control->status(eth); }

bool Port::waitUp(std::chrono::milliseconds timeout) { return control->waitUp(eth, timeout); }

void Port::setEnabled(bool enabled) { control->setEnabled(eth, enabled); }

LinkSpeed Port::speed() { return control->speed(eth); }

void Port::setSpeed(LinkSpeed speed, Fec fec) { control->setSpeed(eth, speed, fec); }

std::vector<uint32_t> Port::sharesSpeedWith() const { return control->sharesSpeedWith(eth); }

PortStats Port::stats() { return control->stats(eth); }

}  // namespace vrt
