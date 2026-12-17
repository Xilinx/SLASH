/**
 * The MIT License (MIT)
 * Copyright (c) 2026 Advanced Micro Devices, Inc. All rights reserved.
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in
 * all copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
 * THE SOFTWARE.
 */

#include "../libvrtdpp/src/connection.hpp"

#include <gtest/gtest.h>

#include <chrono>
#include <condition_variable>
#include <fcntl.h>
#include <future>
#include <mutex>
#include <thread>

namespace {
using namespace std::chrono_literals;
std::mutex mutex;
std::condition_variable changed;
unsigned active = 0;
bool release = false;

// Keep each transfer in the C API until the test observes both guards.
enum vrtd_ret holdTransfer()
{
    std::unique_lock<std::mutex> lock(mutex);
    ++active;
    changed.notify_all();
    const bool released = changed.wait_for(lock, 5s, [] { return release; });
    --active;
    return released ? VRTD_RET_OK : VRTD_RET_BAD_LIB_CALL;
}
} // namespace

extern "C" int __wrap_vrtd_connect(const char *)
{
    return open("/dev/null", O_RDWR | O_CLOEXEC);
}

extern "C" enum vrtd_ret __wrap_vrtd_buffer_sync_to_device(
    struct vrtd_buffer *, uint64_t, uint64_t)
{
    return holdTransfer();
}

extern "C" enum vrtd_ret __wrap_vrtd_buffer_sync_from_device(
    struct vrtd_buffer *, uint64_t, uint64_t)
{
    return holdTransfer();
}

TEST(ConnectionDmaTest, DistinctBuffersOverlapAndCloseDrainsTransfers)
{
    vrtd::detail::Connection connection("test");
    struct vrtd_buffer first = {}, second = {};
    release = false;
    auto upload = std::async(std::launch::async, [&] {
        connection.syncBufferToDevice(&first, 0, 4096);
    });
    auto download = std::async(std::launch::async, [&] {
        connection.syncBufferFromDevice(&second, 0, 4096);
    });
    {
        std::unique_lock<std::mutex> lock(mutex);
        EXPECT_TRUE(changed.wait_for(lock, 2s, [] { return active == 2; }));
    }

    auto closing = std::async(std::launch::async, [&] { connection.close(); });
    const auto deadline = std::chrono::steady_clock::now() + 2s;
    while (!connection.isClosed() && std::chrono::steady_clock::now() < deadline) {
        std::this_thread::yield();
    }
    EXPECT_TRUE(connection.isClosed());
    EXPECT_EQ(closing.wait_for(0s), std::future_status::timeout);
    {
        std::lock_guard<std::mutex> lock(mutex);
        release = true;
    }
    changed.notify_all();
    upload.get();
    download.get();
    closing.get();
}
