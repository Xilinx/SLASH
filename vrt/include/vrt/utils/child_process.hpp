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

#ifndef VRT_CHILD_PROCESS_HPP
#define VRT_CHILD_PROCESS_HPP

#include <sys/types.h>

#include <chrono>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

namespace vrt {

/**
 * @brief A child process started by VRT, such as the vpp_emu or vpp_sim runtime.
 *
 * The process is started with posix_spawn, so its PID is known. VRT uses it to tell whether the
 * runtime is still alive while it waits for a reply, and to report how it ended: exit status or
 * signal. The destructor stops the process if it is still running and always reaps it.
 */
class ChildProcess {
   public:
    /**
     * @brief Starts a child process.
     *
     * @param executable Path of the program to run.
     * @param args Argument vector passed to the program, argv[0] included.
     * @param workingDir Directory the program runs in. Empty keeps the current directory.
     * @throws std::runtime_error if the process cannot be started.
     */
    ChildProcess(const std::string& executable, const std::vector<std::string>& args,
                 const std::string& workingDir);

    /**
     * @brief Stops the process if it still runs (SIGTERM, then SIGKILL) and reaps it.
     */
    ~ChildProcess();

    ChildProcess(const ChildProcess&) = delete;
    ChildProcess& operator=(const ChildProcess&) = delete;
    ChildProcess(ChildProcess&&) = delete;
    ChildProcess& operator=(ChildProcess&&) = delete;

    /**
     * @brief Returns the PID of the process.
     */
    pid_t pid() const { return pid_; }

    /**
     * @brief Returns a short description such as "vpp_emu (pid 1234)" for messages.
     */
    const std::string& describe() const { return description; }

    /**
     * @brief Checks, without blocking, whether the process is still running.
     *
     * Reaps the process if it has ended.
     */
    bool running();

    /**
     * @brief Returns how the process ended, or nothing while it runs.
     *
     * The text reads "exited with status 1" or "was killed by signal 11 (Segmentation fault)".
     */
    std::optional<std::string> exitStatus();

    /**
     * @brief Returns true if the process ended with exit status 0.
     */
    bool exitedCleanly();

    /**
     * @brief Waits for the process to end.
     *
     * @param timeout How long to wait.
     * @return true if the process has ended within the timeout.
     */
    bool waitForExit(std::chrono::milliseconds timeout);

    /**
     * @brief Ends the process and reaps it.
     *
     * Gives the process @p grace to exit on its own, then sends SIGTERM, and SIGKILL if it is
     * still there after @p termGrace. Does not throw.
     */
    void stop(std::chrono::milliseconds grace,
              std::chrono::milliseconds termGrace = std::chrono::milliseconds(2000)) noexcept;

   private:
    bool pollLocked();

    pid_t pid_ = -1;
    std::string description;
    std::mutex mutex;
    bool reaped = false;
    std::string status;
    bool cleanExit = false;
};

}  // namespace vrt

#endif  // VRT_CHILD_PROCESS_HPP
