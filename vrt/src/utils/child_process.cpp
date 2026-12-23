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

#include <vrt/utils/child_process.hpp>

#include <signal.h>
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>

#include <cerrno>
#include <cstring>
#include <filesystem>
#include <stdexcept>
#include <thread>

extern char** environ;

namespace vrt {

namespace {

constexpr std::chrono::milliseconds PollInterval(10);

std::string describeWaitStatus(int status) {
    if (WIFEXITED(status)) {
        return "exited with status " + std::to_string(WEXITSTATUS(status));
    }
    if (WIFSIGNALED(status)) {
        int sig = WTERMSIG(status);
        const char* name = ::strsignal(sig);
        std::string text = "was killed by signal " + std::to_string(sig);
        if (name != nullptr) {
            text += std::string(" (") + name + ")";
        }
        return text;
    }
    return "ended with wait status " + std::to_string(status);
}

}  // namespace

ChildProcess::ChildProcess(const std::string& executable, const std::vector<std::string>& args,
                           const std::string& workingDir) {
    std::vector<char*> argv;
    argv.reserve(args.size() + 1);
    for (const auto& arg : args) {
        argv.push_back(const_cast<char*>(arg.c_str()));
    }
    argv.push_back(nullptr);

    posix_spawn_file_actions_t fileActions;
    int rc = posix_spawn_file_actions_init(&fileActions);
    if (rc != 0) {
        throw std::runtime_error(std::string("posix_spawn_file_actions_init failed: ") +
                                 std::strerror(rc));
    }
    if (!workingDir.empty()) {
        rc = posix_spawn_file_actions_addchdir_np(&fileActions, workingDir.c_str());
        if (rc != 0) {
            posix_spawn_file_actions_destroy(&fileActions);
            throw std::runtime_error(std::string("posix_spawn_file_actions_addchdir_np failed: ") +
                                     std::strerror(rc));
        }
    }

    posix_spawnattr_t attr;
    rc = posix_spawnattr_init(&attr);
    if (rc != 0) {
        posix_spawn_file_actions_destroy(&fileActions);
        throw std::runtime_error(std::string("posix_spawnattr_init failed: ") + std::strerror(rc));
    }
    // The child starts with default signal handling and nothing blocked, whatever the
    // application did with its own signals.
    sigset_t allSignals;
    sigfillset(&allSignals);
    sigset_t noSignals;
    sigemptyset(&noSignals);
    posix_spawnattr_setsigdefault(&attr, &allSignals);
    posix_spawnattr_setsigmask(&attr, &noSignals);
    posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK);

    pid_t child = -1;
    rc = posix_spawn(&child, executable.c_str(), &fileActions, &attr, argv.data(), environ);
    posix_spawn_file_actions_destroy(&fileActions);
    posix_spawnattr_destroy(&attr);
    if (rc != 0) {
        throw std::runtime_error("Could not start " + executable + ": " + std::strerror(rc));
    }

    pid_ = child;
    description = std::filesystem::path(executable).filename().string() + " (pid " +
                  std::to_string(pid_) + ")";
}

ChildProcess::~ChildProcess() { stop(std::chrono::milliseconds(0)); }

bool ChildProcess::pollLocked() {
    if (reaped) {
        return false;
    }
    int st = 0;
    pid_t r;
    do {
        r = ::waitpid(pid_, &st, WNOHANG);
    } while (r < 0 && errno == EINTR);
    if (r == 0) {
        return true;
    }
    reaped = true;
    if (r == pid_) {
        status = describeWaitStatus(st);
        cleanExit = WIFEXITED(st) && WEXITSTATUS(st) == 0;
    } else {
        // ECHILD: the process is gone but was reaped elsewhere, for example because the
        // application set SIGCHLD to SIG_IGN.
        status = "exited (exit status not available)";
        cleanExit = false;
    }
    return false;
}

bool ChildProcess::running() {
    std::lock_guard<std::mutex> lock(mutex);
    return pollLocked();
}

std::optional<std::string> ChildProcess::exitStatus() {
    std::lock_guard<std::mutex> lock(mutex);
    if (pollLocked()) {
        return std::nullopt;
    }
    return status;
}

bool ChildProcess::exitedCleanly() {
    std::lock_guard<std::mutex> lock(mutex);
    return !pollLocked() && cleanExit;
}

bool ChildProcess::waitForExit(std::chrono::milliseconds timeout) {
    const auto deadline = std::chrono::steady_clock::now() + timeout;
    while (running()) {
        if (std::chrono::steady_clock::now() >= deadline) {
            return false;
        }
        std::this_thread::sleep_for(PollInterval);
    }
    return true;
}

void ChildProcess::stop(std::chrono::milliseconds grace,
                        std::chrono::milliseconds termGrace) noexcept {
    if (pid_ <= 0) {
        return;
    }
    if (waitForExit(grace)) {
        return;
    }
    ::kill(pid_, SIGTERM);
    if (waitForExit(termGrace)) {
        return;
    }
    ::kill(pid_, SIGKILL);
    // SIGKILL cannot be caught; the wait ends unless the process is stuck in the kernel.
    while (!waitForExit(std::chrono::milliseconds(1000))) {
    }
}

}  // namespace vrt
