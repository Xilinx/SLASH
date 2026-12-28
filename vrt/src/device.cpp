/**
 * The MIT License (MIT)
 * Copyright (c) 2025-2026 Advanced Micro Devices, Inc. All rights reserved.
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

/**
 * @file device.cpp
 * @brief Device class implementation.
 */

#include <vrt/device.hpp>
#include <vrt/network/dcmac_control.hpp>

#include <unistd.h>

#include <cctype>
#include <cerrno>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <limits>
#include <vrtd/bar.hpp>
#include <vrtd/error.hpp>

#include <vrt/utils/filesystem_cache.hpp>

namespace vrt {
namespace impl {

namespace {

// Normalize a user-supplied BDF to board-level "DDDD:BB:DD" for vrtd lookup.
// Strips function digit (.F) if present, prepends domain 0000: if missing.
std::string normalizeBdfForVrtd(const std::string& bdf) {
    std::string result = bdf;

    // Strip function digit
    auto dot = result.rfind('.');
    if (dot != std::string::npos) {
        std::cerr << "Warning: BDF '" << bdf
                  << "' contains a PF function number; "
                  << "stripping " << result.substr(dot)
                  << " — use board address instead"
                  << std::endl;
        result = result.substr(0, dot);
    }

    // Prepend domain if missing (only one colon means short BDF)
    const auto firstColon = result.find(':');
    const auto lastColon = result.rfind(':');
    if (firstColon == std::string::npos || firstColon == lastColon) {
        result = "0000:" + result;
    }
    return result;
}

// Normalize a user-supplied BDF to board-level "BB:DD" (no domain, no function).
std::string normalizeBdfLegacy(const std::string& bdf) {
    std::string result = bdf;

    // Strip function digit
    auto dot = result.rfind('.');
    if (dot != std::string::npos) {
        result = result.substr(0, dot);
    }

    // Strip domain
    const auto firstColon = result.find(':');
    const auto lastColon = result.rfind(':');
    if (firstColon != std::string::npos && firstColon != lastColon) {
        result = result.substr(firstColon + 1);
    }
    return result;
}

// Time the emulation or simulation executable gets to open its socket
// (VRT_EMU_STARTUP_TIMEOUT_MS overrides it; 0 means no limit).
constexpr std::chrono::milliseconds DefaultStartupTimeout(60000);

std::string makeZmqURLFromBinaryDirCommand(const std::string& execPath) {
    std::filesystem::path path(execPath);
    return "ipc://" + (path.parent_path() / "zmq.socket").string();
}

vrtd::ShellType toVrtdShellType(ShellType shellType) {
    switch (shellType) {
    case ShellType::SERVICE:
        return vrtd::ShellType::Service;
    case ShellType::COMPUTE:
        return vrtd::ShellType::Compute;
    default:
        throw std::runtime_error("Unknown vbin shell type");
    }
}

bool parseEmuArgIndex(const std::string& argName, std::size_t& outIdx) {
    if (argName.size() < 4 || argName.rfind("arg", 0) != 0) {
        return false;
    }
    std::size_t value = 0;
    bool hasDigit = false;
    for (std::size_t i = 3; i < argName.size(); ++i) {
        unsigned char c = static_cast<unsigned char>(argName[i]);
        if (!std::isdigit(c)) {
            return false;
        }
        hasDigit = true;
        value = value * 10 + static_cast<std::size_t>(c - '0');
    }
    if (!hasDigit) {
        return false;
    }
    outIdx = value;
    return true;
}

void applyEmuManifestToKernels(const std::string& manifestPath, std::map<std::string, Kernel>& kernels) {
    if (manifestPath.empty()) {
        throw std::runtime_error("EMU manifest missing from vrtbin");
    }

    std::ifstream in(manifestPath);
    if (!in.is_open()) {
        throw std::runtime_error("EMU manifest path unreadable: " + manifestPath);
    }

    Json::Value root;
    Json::Reader reader;
    if (!reader.parse(in, root) || !root.isObject()) {
        throw std::runtime_error("Failed to parse EMU manifest: " + manifestPath);
    }

    std::size_t appliedCallKinds = 0;
    std::size_t appliedFetchRoutes = 0;

    const Json::Value manifestKernels = root["kernels"];
    if (!manifestKernels.isArray()) {
        throw std::runtime_error("EMU manifest missing required array: kernels");
    }
    if (manifestKernels.isArray()) {
        for (const auto& k : manifestKernels) {
            if (!k.isObject()) continue;
            const std::string instance = k.get("instance", "").asString();
            if (instance.empty()) continue;
            auto it = kernels.find(instance);
            if (it == kernels.end()) continue;

            std::vector<std::string> kinds;
            const Json::Value callArgs = k["call_args"];
            if (callArgs.isArray()) {
                for (const auto& ca : callArgs) {
                    if (!ca.isObject()) continue;
                    const std::string argName = ca.get("arg", "").asString();
                    const std::string kind = ca.get("kind", "").asString();
                    std::size_t idx = 0;
                    if (kind.empty() || !parseEmuArgIndex(argName, idx)) continue;
                    if (idx >= kinds.size()) {
                        kinds.resize(idx + 1);
                    }
                    kinds[idx] = kind;
                }
            }
            if (!kinds.empty()) {
                it->second.setEmuCallArgKinds(kinds);
                appliedCallKinds += 1;
            }
        }
    }

    std::map<std::string, std::map<uint32_t, std::string>> fetchRoutesByKernel;
    const Json::Value fetch = root["fetch"];
    if (!fetch.isObject()) {
        throw std::runtime_error("EMU manifest missing required object: fetch");
    }
    const Json::Value fetchScalar = fetch["scalar"];
    if (!fetchScalar.isArray()) {
        throw std::runtime_error("EMU manifest missing required array: fetch.scalar");
    }
    if (fetchScalar.isArray()) {
        for (const auto& route : fetchScalar) {
            if (!route.isObject()) continue;
            const std::string functionName = route.get("function", "").asString();
            const std::string argName = route.get("arg", "").asString();
            if (functionName.empty() || argName.empty()) continue;
            const Json::Value source = route["source"];
            if (!source.isObject()) continue;
            const Json::Value regOff = source["register_offset"];
            if (!regOff.isUInt() && !regOff.isInt()) continue;
            const uint32_t offset = regOff.asUInt();
            fetchRoutesByKernel[functionName][offset] = argName;
        }
    }

    for (auto& kv : fetchRoutesByKernel) {
        auto it = kernels.find(kv.first);
        if (it == kernels.end()) continue;
        it->second.setEmuFetchScalarArgByOffset(kv.second);
        appliedFetchRoutes += kv.second.size();
    }

    utils::Logger::log(utils::LogLevel::DEBUG, __PRETTY_FUNCTION__,
                       "Applied EMU manifest metadata: call-kind kernels={}, fetch routes={}",
                       appliedCallKinds, appliedFetchRoutes);
}

}  // namespace

Device::Device(const std::string& bdf, const std::string& vrtbinPath, bool program,
               ProgramType programType)
    : vrtbin(vrtbinPath, bdf) {
    this->bdf = normalizeBdfLegacy(bdf);
    this->bdfFull = normalizeBdfForVrtd(bdf);
    this->allocator = new Allocator();
    this->systemMap = this->vrtbin.getSystemMapPath();
    this->pdiPath = this->vrtbin.getPdiPath();
    this->pdiPaths = this->vrtbin.getPdiPaths();
    this->programType = programType;
    this->platform = vrtbin.getPlatform();
    this->requiredShell = vrtbin.getShellType();
    if (platform == Platform::HARDWARE) {
        const char *vrtdSocket = std::getenv("VRTD_SOCKET");
        if (vrtdSocket != nullptr && vrtdSocket[0] != '\0') {
            vrtdSession = std::make_shared<vrtd::Session>(vrtdSocket);
        } else {
            vrtdSession = std::make_shared<vrtd::Session>();
        }
        vrtdDevice = vrtdSession->getDeviceByBdf(bdfFull);
        if (program) {
            programDevice();
        }
        parseSystemMap();
        if (program && !kernels.empty()) {
            sleep(1); // wait for device to be ready after programming before accessing BAR

        }
        if (program && vrtdDevice.has_value() && clockFreq > 0) {
            // Program the user clock to the achieved (timed) frequency recorded
            // in the vbin, rounding down so the user logic never runs faster
            // than it was timed for. The user may still override afterwards via
            // setFrequency().
            if (clockFreq > std::numeric_limits<uint32_t>::max()) {
                throw std::runtime_error(
                    "Achieved clock frequency exceeds vrtd clock API limits");
            }
            uint32_t achieved =
                vrtdDevice->setUserClockRateRoundDown(static_cast<uint32_t>(clockFreq));
            utils::Logger::log(utils::LogLevel::INFO, __PRETTY_FUNCTION__,
                       "Programmed user clock to {} Hz (target {} Hz)", achieved, clockFreq);
        }
        if (program && vrtdDevice.has_value() && boundaryClockFreq > 0) {
            // Shells with the HBM strip: the boundary clock runs the user region's side of the HBM
            // ports. Program it to the frequency the user region was timed for, never above;
            // below 400 MHz each HBM port gets less than 12.8 GB/s.
            if (boundaryClockFreq > std::numeric_limits<uint32_t>::max()) {
                throw std::runtime_error(
                    "Boundary clock frequency exceeds vrtd clock API limits");
            }
            uint32_t achieved = 0;
            try {
                achieved = vrtdDevice->setClockRate(
                    vrtd::ClockRegion::Boundary, static_cast<uint32_t>(boundaryClockFreq), true);
            } catch (const vrtd::Error& e) {
                // A vrtd without the boundary region: on the compute shell the boundary clock is
                // the service region wizard.
                if (requiredShell != ShellType::COMPUTE) {
                    throw;
                }
                achieved = vrtdDevice->setClockRate(
                    vrtd::ClockRegion::Service, static_cast<uint32_t>(boundaryClockFreq), true);
            }
            utils::Logger::log(utils::LogLevel::INFO, __PRETTY_FUNCTION__,
                       "Programmed HBM boundary clock to {} Hz (target {} Hz)", achieved,
                       boundaryClockFreq);
        }
    } else if (platform == Platform::EMULATION) {
        std::string emulationExecPath = this->vrtbin.getEmulationExec();
        if (emulationExecPath.empty()) {
            throw std::runtime_error("Emulation executable vpp_emu not found in vrtbin");
        }
        if (::access(emulationExecPath.c_str(), X_OK) != 0) {
            throw std::runtime_error("Emulation executable is not runnable: " + emulationExecPath +
                                     " (" + std::strerror(errno) + ")");
        }

        // Bind the server to the per-device socket derived from the executable's
        // (per-BDF) extraction directory, before parseSystemMap() hands the server
        // to each kernel via setServer().
        this->zmqServer =
            std::make_shared<ZmqServer>(makeZmqURLFromBinaryDirCommand(emulationExecPath));
        parseSystemMap();
        applyEmuManifestToKernels(this->vrtbin.getEmulationManifest(), kernels);

        startRuntime(emulationExecPath, "Emulation");

    } else {
        std::string simulationExecPath = this->vrtbin.getSimulationExec();
        if (simulationExecPath.empty()) {
            throw std::runtime_error("Simulation executable vpp_sim not found in vrtbin");
        }
        if (::access(simulationExecPath.c_str(), X_OK) != 0) {
            throw std::runtime_error("Simulation executable is not runnable: " +
                                     simulationExecPath + " (" + std::strerror(errno) + ")");
        }

        // Bind the server to the per-device socket derived from the executable's
        // (per-BDF) extraction directory, before parseSystemMap() hands the server
        // to each kernel via setServer().
        this->zmqServer =
            std::make_shared<ZmqServer>(makeZmqURLFromBinaryDirCommand(simulationExecPath));
        parseSystemMap();

        startRuntime(simulationExecPath, "Simulation");
    }
    if (platform == Platform::HARDWARE && vrtdDevice.has_value()) {
        for (auto& qdmaCon : qdmaConnections) {
            qdmaIntfs.emplace_back(new QdmaIntf(*vrtdDevice, qdmaCon.getQid(),
                                                qdmaCon.getDirection()));
        }
    }
}

Device::~Device() {
    cleanup();
    delete allocator;
    allocator = nullptr;
}

void Device::parseSystemMap() {
    XMLParser parser(systemMap);
    parser.parseXML();
    clockFreq = parser.getClockFrequency();
    boundaryClockFreq = parser.getBoundaryClockFrequency();
    this->platform = parser.getPlatform();
    this->requiredShell = parser.getShellType();
    kernels = parser.getKernels();

    std::optional<vrtd::Bar> barHandle = std::nullopt;
    if (platform == Platform::HARDWARE && vrtdDevice.has_value()) {
        barHandle = vrtdDevice->getBar(bar);
    }

    for (auto&kernel : kernels) {
        kernel.second.setPlatform(platform);
        kernel.second.setVrtdBar(barHandle);
        kernel.second.setServer(zmqServer);
    }
    this->qdmaConnections = parser.getQdmaConnections();
    this->ethernet = parser.getEthernet();
    this->dcmacControl.reset();
}

std::shared_ptr<network::DcmacControl> Device::getDcmacControl() {
    if (platform != Platform::HARDWARE) {
        throw std::runtime_error(
            "Ethernet ports: not supported on this platform (hardware only; emulation and "
            "simulation have no DCMAC)");
    }
    if (!ethernet.enabled) {
        throw std::runtime_error(
            "Ethernet ports: not supported on this platform (the design has no [network] eth_N)");
    }
    if (!dcmacControl) {
        if (!vrtdDevice.has_value()) {
            throw std::runtime_error("Ethernet ports: no vrtd device");
        }
        auto bar = std::make_shared<vrtd::BarFile>(
            vrtdDevice->getBar(network::reg::BAR).openBarFile());
        dcmacControl = std::make_shared<network::DcmacControl>(
            std::make_unique<network::BarRegisterIo>(bar), ethernet.cages, ethernet.dynamicRate,
            network::Timing{}, "/tmp/vrt-" + bdfFull + "-sl-anchor.lock");
    }
    return dcmacControl;
}

std::vector<Port> Device::getPorts() {
    std::vector<Port> ports;
    if (platform != Platform::HARDWARE || !ethernet.enabled) {
        return ports;
    }
    auto control = getDcmacControl();
    for (uint32_t eth : ethernet.cages) {
        ports.emplace_back(control, eth);
    }
    return ports;
}

Port Device::getPort(uint32_t eth) { return Port(getDcmacControl(), eth); }

bool Device::setSpeed(LinkSpeed speed, Fec fec, std::chrono::milliseconds wait, unsigned tries) {
    return getDcmacControl()->setSpeedAll(speed, fec, wait, tries);
}

Kernel Device::getKernel(const std::string& name) {
    auto it = kernels.find(name);
    if (it == kernels.end()) {
        throw std::runtime_error("Kernel '" + name + "' not found in system_map metadata");
    }
    return it->second;
}

void Device::cleanup() {
    if (cleanupDone) {
        return;
    }
    cleanupDone = true;

    if (platform == Platform::HARDWARE) {
        for (auto qdmaIntf_ : qdmaIntfs) {
            delete qdmaIntf_;
        }
        qdmaIntfs.clear();
    } else if (platform == Platform::EMULATION || platform == Platform::SIMULATION) {
        stopRuntime();
    }
}

void Device::startRuntime(const std::string& execPath, const std::string& kind) {
    const std::filesystem::path path(execPath);
    const std::string dir = path.parent_path().string();
    const std::string argv0 = dir.empty() ? execPath : "./" + path.filename().string();
    runtimeProcess = std::make_shared<ChildProcess>(
        execPath, std::vector<std::string>{argv0, makeZmqURLFromBinaryDirCommand(execPath)}, dir);
    zmqServer->setPeer(runtimeProcess);

    const auto startupTimeout =
        ZmqServer::timeoutFromEnv("VRT_EMU_STARTUP_TIMEOUT_MS", DefaultStartupTimeout);
    try {
        zmqServer->waitForPeer(startupTimeout);
        if (platform == Platform::SIMULATION) {
            Json::Value command;
            command["command"] = "start";
            zmqServer->sendCommand(command);
        }
    } catch (const std::exception& e) {
        stopRuntime();
        throw std::runtime_error(kind + " executable " + execPath + " did not start: " + e.what());
    }
}

void Device::stopRuntime() noexcept {
    if (!runtimeProcess) {
        return;
    }
    try {
        // Ask the runtime to exit if it can still be asked; wait for it as long as for a reply
        // (no limit if the reply timeout is 0). Otherwise end it at once.
        std::chrono::milliseconds grace(0);
        if (zmqServer && zmqServer->usable() && runtimeProcess->running()) {
            try {
                Json::Value exit;
                exit["command"] = "exit";
                zmqServer->sendCommand(exit);
                grace = zmqServer->getReplyTimeout();
                if (grace.count() == 0) {
                    grace = std::chrono::hours(24 * 365);
                }
            } catch (const std::exception& e) {
                utils::Logger::log(utils::LogLevel::WARN, __PRETTY_FUNCTION__,
                                   "Could not ask {} to exit: {}", runtimeProcess->describe(),
                                   e.what());
            }
        }
        runtimeProcess->stop(grace);
        if (!runtimeProcess->exitedCleanly()) {
            utils::Logger::log(utils::LogLevel::WARN, __PRETTY_FUNCTION__, "{} {}",
                               runtimeProcess->describe(),
                               runtimeProcess->exitStatus().value_or("did not end"));
        }
    } catch (...) {
        // cleanup() runs from the destructor and must not throw.
    }
    runtimeProcess.reset();
}

std::string Device::getBdf() { return bdf; }

void Device::programDevice() {
    if (pdiPaths.empty() && !pdiPath.empty()) {
        pdiPaths.push_back(pdiPath);
    }
    if (pdiPaths.empty()) {
        throw std::runtime_error("No PDI files found for programming");
    }

    for (const auto& pdi : pdiPaths) {
        utils::Logger::log(utils::LogLevel::INFO, __PRETTY_FUNCTION__,
                           "Programming PDI via vrtd design writer {}", pdi);
        getVrtdDevice().designWriteFile(pdi, toVrtdShellType(requiredShell));
    }
}

void Device::setFrequency(uint64_t freq) {
    if (platform == Platform::HARDWARE) {
        if (freq > clockFreq) {
            utils::Logger::log(utils::LogLevel::WARN, __PRETTY_FUNCTION__,
                               "Setting frequency {}, which is higher than max frequency {}", freq,
                               clockFreq);
        }
        if (freq > std::numeric_limits<uint32_t>::max()) {
            throw std::runtime_error("Requested frequency exceeds vrtd clock API limits");
        }
        getVrtdDevice().setUserClockRate(static_cast<uint32_t>(freq));
    }
}

uint64_t Device::getFrequency() {
    if (platform == Platform::HARDWARE) {
        return getVrtdDevice().getUserClockRate();
    } else {
        return 0;
    }
}

uint64_t Device::getMaxFrequency() {
    if (platform == Platform::HARDWARE) {
        return clockFreq;
    } else {
        return 0;
    }
}

void Device::resetRegion() {
    if (platform != Platform::HARDWARE || !vrtdDevice.has_value()) {
        return;
    }
    try {
        vrtd::RegionStatus st = vrtdDevice->resetRegion();
        utils::Logger::log(utils::LogLevel::INFO, __PRETTY_FUNCTION__,
                           "User region reset (strip STATUS 0x{:x})", st.status);
    } catch (const std::exception& e) {
        throw std::runtime_error(std::string("User region reset failed: ") + e.what());
    }
}

uint64_t Device::getStalledHbmPorts() {
    if (platform != Platform::HARDWARE || !vrtdDevice.has_value()) {
        return 0;
    }
    return vrtdDevice->getRegionStatus().stalled;
}

void Device::findPlatform() {
    XMLParser parser(systemMap);
    parser.parseXML();
    this->platform = parser.getPlatform();
}

Platform Device::getPlatform() { return platform; }

std::shared_ptr<ZmqServer> Device::getZmqServer() { return zmqServer; }

std::vector<QdmaConnection> Device::getQdmaConnections() { return qdmaConnections; }

Allocator* Device::getAllocator() { return allocator; }

vrtd::Device& Device::getVrtdDevice() {
    if (!vrtdDevice.has_value()) {
        throw std::runtime_error("vrtd device not initialized");
    }
    return *vrtdDevice;
}

const vrtd::Device& Device::getVrtdDevice() const {
    if (!vrtdDevice.has_value()) {
        throw std::runtime_error("vrtd device not initialized");
    }
    return *vrtdDevice;
}

std::vector<QdmaIntf*> Device::getQdmaInterfaces() { return qdmaIntfs; }

}  // namespace impl
}  // namespace vrt
