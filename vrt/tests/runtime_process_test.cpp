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

// Tests for the handling of the vpp_emu/vpp_sim process: a runtime that exits at startup, never
// opens its socket, crashes in the middle of a run or stops answering must give a clear error
// within a bounded time, and must leave no process behind. The runtime is the fake in
// tests/fixtures/fake_runtime, driven by VRT_FAKE_RUNTIME_MODE.

#include <gmock/gmock.h>
#include <gtest/gtest.h>
#include <unistd.h>

#include <chrono>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>
#include <vrt/device.hpp>
#include <vrt/kernel.hpp>
#include <vrt/utils/platform.hpp>
#include <vrt/utils/zmq_server.hpp>

#include "test_helpers.hpp"

using ::testing::HasSubstr;
using Clock = std::chrono::steady_clock;

namespace {

// PIDs of the processes whose parent is this test, zombies included.
std::vector<pid_t> childProcesses() {
    std::vector<pid_t> children;
    const pid_t self = ::getpid();
    for (const auto& entry : std::filesystem::directory_iterator("/proc")) {
        const std::string name = entry.path().filename().string();
        if (name.empty() || name.find_first_not_of("0123456789") != std::string::npos) {
            continue;
        }
        std::ifstream stat(entry.path() / "stat");
        std::string line;
        if (!std::getline(stat, line)) {
            continue;
        }
        // Fields after the command name, which is in parentheses: state, then ppid.
        const auto close = line.rfind(')');
        if (close == std::string::npos) {
            continue;
        }
        std::istringstream rest(line.substr(close + 1));
        std::string state;
        pid_t ppid = 0;
        rest >> state >> ppid;
        if (ppid == self) {
            children.push_back(static_cast<pid_t>(std::stol(name)));
        }
    }
    return children;
}

long long secondsSince(Clock::time_point start) {
    return std::chrono::duration_cast<std::chrono::seconds>(Clock::now() - start).count();
}

}  // namespace

class RuntimeProcessTest : public ::testing::TestWithParam<vrt::Platform> {
   protected:
    std::filesystem::path tmpDir;
    std::unique_ptr<ScopedEnv> cachePath;
    std::unique_ptr<ScopedEnv> mode;
    std::unique_ptr<ScopedEnv> startupTimeout;
    std::unique_ptr<ScopedEnv> replyTimeout;

    void SetUp() override {
        tmpDir = makeTempDir("runtime-process-test");
        cachePath = std::make_unique<ScopedEnv>("SLASH_CACHE_PATH", tmpDir.string());
        startupTimeout = std::make_unique<ScopedEnv>("VRT_EMU_STARTUP_TIMEOUT_MS", "1000");
        replyTimeout = std::make_unique<ScopedEnv>("VRT_EMU_REPLY_TIMEOUT_MS", "1000");
        ASSERT_TRUE(childProcesses().empty());
    }

    void TearDown() override {
        mode.reset();
        replyTimeout.reset();
        startupTimeout.reset();
        cachePath.reset();
        std::filesystem::remove_all(tmpDir);
    }

    void setMode(const std::string& value) {
        mode = std::make_unique<ScopedEnv>("VRT_FAKE_RUNTIME_MODE", value);
    }

    const char* vbinPath() const {
        return GetParam() == vrt::Platform::EMULATION ? FAKE_EMU_VBIN_PATH : FAKE_SIM_VBIN_PATH;
    }

    std::string execName() const {
        return GetParam() == vrt::Platform::EMULATION ? "vpp_emu" : "vpp_sim";
    }

    // The request a kernel register read sends on this platform.
    std::string readOperation() const {
        return GetParam() == vrt::Platform::EMULATION ? "readRegister(vadd)" : "fetchScalarSim";
    }

    vrt::Device openDevice() { return vrt::Device("0000:00:00", vbinPath(), false); }

    // Reads a register until a read throws, at most @p attempts times; returns the message.
    std::string readUntilFailure(vrt::Kernel& kernel, int attempts) {
        for (int i = 0; i < attempts; ++i) {
            try {
                kernel.read(0x10);
            } catch (const std::runtime_error& e) {
                return e.what();
            }
        }
        return "";
    }
};

TEST_P(RuntimeProcessTest, ServingRuntimeStopsCleanly) {
    setMode("serve");
    vrt::Device device = openDevice();
    vrt::Kernel kernel = device.getKernel("vadd");
    EXPECT_EQ(kernel.read(0x10), 0u);
    EXPECT_FALSE(childProcesses().empty());

    const auto start = Clock::now();
    device.cleanup();
    EXPECT_LT(secondsSince(start), 5);
    EXPECT_TRUE(childProcesses().empty());
}

TEST_P(RuntimeProcessTest, RuntimeExitingAtStartupFailsConstruction) {
    setMode("exit:3");
    const auto start = Clock::now();
    try {
        vrt::Device device = openDevice();
        FAIL() << "Device construction did not throw";
    } catch (const std::runtime_error& e) {
        const std::string message = e.what();
        EXPECT_THAT(message, HasSubstr("did not start"));
        EXPECT_THAT(message, HasSubstr(execName() + " (pid "));
        EXPECT_THAT(message, HasSubstr("exited with status 3"));
    }
    EXPECT_LT(secondsSince(start), 5);
    EXPECT_TRUE(childProcesses().empty());
}

TEST_P(RuntimeProcessTest, RuntimeNeverOpeningSocketFailsConstruction) {
    setMode("hang");
    const auto start = Clock::now();
    try {
        vrt::Device device = openDevice();
        FAIL() << "Device construction did not throw";
    } catch (const std::runtime_error& e) {
        const std::string message = e.what();
        EXPECT_THAT(message, HasSubstr("did not start"));
        EXPECT_THAT(message, HasSubstr("timed out after 1000 ms"));
        EXPECT_THAT(message, HasSubstr(execName() + " (pid "));
        EXPECT_THAT(message, HasSubstr("did not open ipc://"));
    }
    // 1 s startup timeout, then SIGTERM (ignored by the fake) and SIGKILL after 2 s.
    EXPECT_LT(secondsSince(start), 10);
    EXPECT_TRUE(childProcesses().empty());
}

TEST_P(RuntimeProcessTest, RuntimeCrashingMidRunFailsNextCall) {
    setMode("crash:3");
    vrt::Device device = openDevice();
    vrt::Kernel kernel = device.getKernel("vadd");

    const auto start = Clock::now();
    const std::string message = readUntilFailure(kernel, 10);
    EXPECT_LT(secondsSince(start), 5);
    EXPECT_THAT(message, HasSubstr("ZMQ " + readOperation() + " failed: " + execName() + " (pid "));
    EXPECT_THAT(message, HasSubstr("was killed by signal 6"));

    // A later call repeats the cause instead of reporting a socket state error.
    try {
        kernel.read(0x10);
        FAIL() << "read after the crash did not throw";
    } catch (const std::runtime_error& e) {
        const std::string again = e.what();
        EXPECT_THAT(again, HasSubstr("unusable after an earlier error"));
        EXPECT_THAT(again, HasSubstr("was killed by signal 6"));
    }

    const auto cleanupStart = Clock::now();
    device.cleanup();
    EXPECT_LT(secondsSince(cleanupStart), 5);
    EXPECT_TRUE(childProcesses().empty());
}

TEST_P(RuntimeProcessTest, RuntimeStallingMidRunTimesOut) {
    setMode("stall:2");
    vrt::Device device = openDevice();
    vrt::Kernel kernel = device.getKernel("vadd");

    const auto start = Clock::now();
    const std::string message = readUntilFailure(kernel, 10);
    EXPECT_LT(secondsSince(start), 5);
    EXPECT_THAT(message, HasSubstr("ZMQ " + readOperation() +
                                   " timed out after 1000 ms waiting for a reply from " +
                                   execName() + " (pid "));

    try {
        kernel.read(0x10);
        FAIL() << "read after the timeout did not throw";
    } catch (const std::runtime_error& e) {
        EXPECT_THAT(std::string(e.what()), HasSubstr("unusable after an earlier error"));
    }

    // The fake ignores SIGTERM, so cleanup has to fall back to SIGKILL.
    const auto cleanupStart = Clock::now();
    device.cleanup();
    EXPECT_LT(secondsSince(cleanupStart), 10);
    EXPECT_TRUE(childProcesses().empty());
}

TEST_P(RuntimeProcessTest, DestructorAfterCrashDoesNotThrow) {
    setMode("crash:1");
    {
        vrt::Device device = openDevice();
        vrt::Kernel kernel = device.getKernel("vadd");
        EXPECT_FALSE(readUntilFailure(kernel, 10).empty());
        // No cleanup(): the destructor has to deal with the dead runtime.
    }
    EXPECT_TRUE(childProcesses().empty());
}

INSTANTIATE_TEST_SUITE_P(Platforms, RuntimeProcessTest,
                         ::testing::Values(vrt::Platform::EMULATION, vrt::Platform::SIMULATION),
                         [](const ::testing::TestParamInfo<vrt::Platform>& info) {
                             return info.param == vrt::Platform::EMULATION ? "Emulation"
                                                                           : "Simulation";
                         });

TEST(ZmqServerTimeoutTest, TimeoutFromEnv) {
    const std::chrono::milliseconds fallback(1234);
    {
        ScopedEnv env("VRT_TEST_TIMEOUT_MS");
        EXPECT_EQ(vrt::ZmqServer::timeoutFromEnv("VRT_TEST_TIMEOUT_MS", fallback), fallback);
    }
    {
        ScopedEnv env("VRT_TEST_TIMEOUT_MS", "250");
        EXPECT_EQ(vrt::ZmqServer::timeoutFromEnv("VRT_TEST_TIMEOUT_MS", fallback).count(), 250);
    }
    {
        ScopedEnv env("VRT_TEST_TIMEOUT_MS", "0");
        EXPECT_EQ(vrt::ZmqServer::timeoutFromEnv("VRT_TEST_TIMEOUT_MS", fallback).count(), 0);
    }
    for (const char* bad : {"abc", "-5", "10ms", ""}) {
        ScopedEnv env("VRT_TEST_TIMEOUT_MS", bad);
        EXPECT_EQ(vrt::ZmqServer::timeoutFromEnv("VRT_TEST_TIMEOUT_MS", fallback), fallback)
            << "value '" << bad << "'";
    }
}
