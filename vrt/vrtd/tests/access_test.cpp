/**
 * SPDX-License-Identifier: MIT
 *
 * /dev/null (char 1:3) stands in for an access node in a fake sysfs tree, so
 * no slash driver is needed.
 */

#include <gtest/gtest.h>

#include <cerrno>
#include <cstdlib>
#include <filesystem>
#include <string>

#include <fcntl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

extern "C" {
#include "access.h"
}

namespace fs = std::filesystem;

class AccessFdTest : public ::testing::Test {
protected:
    fs::path root;

    void SetUp() override {
        char tmpl[] = "/tmp/vrtd_access_test.XXXXXX";
        ASSERT_NE(mkdtemp(tmpl), nullptr);
        root = tmpl;
        fs::create_directories(root / "dev/char");
    }

    void TearDown() override { fs::remove_all(root); }

    /* Point <root>/dev/char/MAJ:MIN at <root>/devices/virtual/<cls>/<name>. */
    void link(dev_t rdev, const std::string& cls, const std::string& name) {
        fs::path target = root / "devices/virtual" / cls / name;
        fs::create_directories(target);
        fs::path l = root / "dev/char" /
                     (std::to_string(major(rdev)) + ":" + std::to_string(minor(rdev)));
        fs::remove(l);
        fs::create_directory_symlink(fs::relative(target, l.parent_path()), l);
    }

    static dev_t devnull() {
        struct stat st {};
        EXPECT_EQ(stat("/dev/null", &st), 0);
        return st.st_rdev;
    }
};

TEST_F(AccessFdTest, AcceptsOpenedAccessNode) {
    link(devnull(), "slash", "slash_access_0000:c1:00");
    int fd = open("/dev/null", O_RDONLY | O_CLOEXEC);
    ASSERT_GE(fd, 0);
    char bdf[VRTD_PCI_BDF_LEN] = {};
    EXPECT_EQ(access_bdf_from_fd(fd, root.c_str(), bdf), 0);
    EXPECT_STREQ(bdf, "0000:c1:00");
    close(fd);
}

TEST_F(AccessFdTest, RejectsOPathFd) {
    link(devnull(), "slash", "slash_access_0000:c1:00");
    int fd = open("/dev/null", O_PATH | O_CLOEXEC);
    ASSERT_GE(fd, 0);
    char bdf[VRTD_PCI_BDF_LEN] = {};
    EXPECT_EQ(access_bdf_from_fd(fd, root.c_str(), bdf), -1);
    EXPECT_EQ(errno, EPERM);
    close(fd);
}

TEST_F(AccessFdTest, RejectsNonCharDevice) {
    fs::path f = root / "regular";
    { FILE* fp = fopen(f.c_str(), "w"); ASSERT_NE(fp, nullptr); fclose(fp); }
    int fd = open(f.c_str(), O_RDONLY | O_CLOEXEC);
    ASSERT_GE(fd, 0);
    char bdf[VRTD_PCI_BDF_LEN] = {};
    EXPECT_EQ(access_bdf_from_fd(fd, root.c_str(), bdf), -1);
    EXPECT_EQ(errno, EPERM);
    close(fd);
}

TEST_F(AccessFdTest, RejectsOtherSlashNodes) {
    /* e.g. /dev/slash_ctl0 lives in the same class but is not an access node. */
    link(devnull(), "slash", "slash_ctl_0000:c1:00.2");
    char bdf[VRTD_PCI_BDF_LEN] = {};
    EXPECT_EQ(access_bdf_from_devnum(devnull(), root.c_str(), bdf), -1);
    EXPECT_EQ(errno, EPERM);
}

TEST_F(AccessFdTest, RejectsWrongClass) {
    link(devnull(), "mem", "slash_access_0000:c1:00");
    char bdf[VRTD_PCI_BDF_LEN] = {};
    EXPECT_EQ(access_bdf_from_devnum(devnull(), root.c_str(), bdf), -1);
    EXPECT_EQ(errno, EPERM);
}

TEST_F(AccessFdTest, RejectsMalformedBdf) {
    for (const char* name : {"slash_access_0000:C1:00", "slash_access_0000:c1:00.2",
                             "slash_access_", "slash_access_../../x"}) {
        link(devnull(), "slash", name);
        char bdf[VRTD_PCI_BDF_LEN] = {};
        EXPECT_EQ(access_bdf_from_devnum(devnull(), root.c_str(), bdf), -1) << name;
    }
}

TEST_F(AccessFdTest, RejectsUnknownDevnum) {
    char bdf[VRTD_PCI_BDF_LEN] = {};
    EXPECT_EQ(access_bdf_from_devnum(makedev(4095, 4095), root.c_str(), bdf), -1);
}

TEST(AccessListTest, SortedAndUnique) {
    struct access_list l {};
    EXPECT_EQ(access_list_add(&l, "0000:e1:00"), 0);
    EXPECT_EQ(access_list_add(&l, "0000:c1:00"), 0);
    EXPECT_EQ(access_list_add(&l, "0000:e1:00"), 0);
    ASSERT_EQ(l.count, 2u);
    EXPECT_STREQ(l.bdf[0], "0000:c1:00");
    EXPECT_STREQ(l.bdf[1], "0000:e1:00");
    EXPECT_EQ(access_list_index_of(&l, "0000:c1:00"), 0);
    EXPECT_EQ(access_list_index_of(&l, "0000:e1:00"), 1);
    EXPECT_EQ(access_list_index_of(&l, "0000:21:00"), -1);
}

TEST(AccessListTest, Capacity) {
    struct access_list l {};
    char bdf[VRTD_PCI_BDF_LEN];
    for (int i = 0; i < ACCESS_MAX_BOARDS; ++i) {
        snprintf(bdf, sizeof(bdf), "0000:%02x:00", i);
        ASSERT_EQ(access_list_add(&l, bdf), 0);
    }
    EXPECT_EQ(access_list_add(&l, "0000:ff:00"), -1);
    EXPECT_EQ(errno, ENOSPC);
    EXPECT_EQ(access_list_add(&l, "0000:00:00"), 0); /* duplicate still fine */
}

TEST(AccessOpcodeTest, ExactlyTheDeviceRequests) {
    int n = 0;
    for (uint16_t op = 0; op <= VRTD_REQ_ATTACH_ACCESS; ++op) {
        n += access_opcode_classify(op) == ACCESS_OPCODE_DEV_NUMBER ? 1 : 0;
    }
    EXPECT_EQ(n, 17);
    EXPECT_EQ(access_opcode_classify(VRTD_REQ_GET_NUM_DEVICES), ACCESS_OPCODE_NO_DEVICE);
    EXPECT_EQ(access_opcode_classify(VRTD_REQ_GET_DEVICE_BY_BDF), ACCESS_OPCODE_NO_DEVICE);
    EXPECT_EQ(access_opcode_classify(VRTD_REQ_CFGMEM_PROGRAM_STATUS), ACCESS_OPCODE_NO_DEVICE);
    EXPECT_EQ(access_opcode_classify(VRTD_REQ_ATTACH_ACCESS), ACCESS_OPCODE_NO_DEVICE);
}

TEST(AccessOpcodeTest, EveryOpcodeClassifiedAndNothingElse) {
    for (uint16_t op = 0; op <= VRTD_REQ_ATTACH_ACCESS; ++op) {
        EXPECT_NE(access_opcode_classify(op), ACCESS_OPCODE_UNKNOWN) << op;
    }
    EXPECT_EQ(access_opcode_classify(VRTD_REQ_ATTACH_ACCESS + 1), ACCESS_OPCODE_UNKNOWN);
    EXPECT_EQ(access_opcode_classify(0xffff), ACCESS_OPCODE_UNKNOWN);
}

/* ---- client_access_gate(): translation in the dispatcher ------------------ */

extern "C" {
#include "config.h"
#include "device.h"
#include "serve.h"
#include "state.h"
}

#include <cstring>
#include <memory>

class AccessGateTest : public ::testing::Test {
protected:
    struct config cfg {};
    struct vrtd state {};
    struct device dev_c1 {}, dev_e1 {};
    struct device *order[2] {};
    std::unique_ptr<struct client> client = std::make_unique<struct client>();

    void SetUp() override {
        snprintf(dev_c1.pci_info.bdf, VRTD_PCI_BDF_LEN, "0000:c1:00");
        snprintf(dev_e1.pci_info.bdf, VRTD_PCI_BDF_LEN, "0000:e1:00");
        cfg.require_access_node = true;
        state.config = &cfg;
        *client = {};
        client->state = &state;
        setDevices({&dev_e1, &dev_c1});   /* global: 0 = e1, 1 = c1 */
    }

    void TearDown() override {
        /* Non-owning view: keep the owning array from freeing stack devices. */
        state.devices.d = nullptr;
        state.devices.len = 0;
        state.devices.cap = 0;
    }

    void setDevices(std::initializer_list<struct device *> devs) {
        size_t i = 0;
        for (auto *d : devs) order[i++] = d;
        state.devices.d = order;
        state.devices.len = i;
        state.devices.cap = 2;
    }

    /* Send a GET_DEVICE_INFO for local @p dev; returns gate result, @p out = rewritten. */
    uint16_t gate(uint32_t dev, uint32_t *out, uint16_t opcode = VRTD_REQ_GET_DEVICE_INFO,
                  uint16_t size = sizeof(uint32_t)) {
        auto *h = reinterpret_cast<struct vrtd_req_header *>(client->inb);
        h->opcode = opcode;
        h->size = size;
        std::memcpy(client->inb + sizeof(*h), &dev, sizeof(dev));
        uint16_t r = client_access_gate(client.get(), h);
        std::memcpy(out, client->inb + sizeof(*h), sizeof(*out));
        return r;
    }
};

TEST_F(AccessGateTest, TranslatesLocalToGlobalByBdf) {
    access_list_add(&client->access, "0000:e1:00");
    access_list_add(&client->access, "0000:c1:00");   /* local: 0 = c1, 1 = e1 */
    uint32_t g;
    EXPECT_EQ(gate(0, &g), VRTD_RET_OK); EXPECT_EQ(g, 1u);  /* c1 */
    EXPECT_EQ(gate(1, &g), VRTD_RET_OK); EXPECT_EQ(g, 0u);  /* e1 */
    EXPECT_EQ(gate(2, &g), VRTD_RET_NOEXIST);
}

TEST_F(AccessGateTest, StableAcrossResetReordering) {
    access_list_add(&client->access, "0000:c1:00");
    access_list_add(&client->access, "0000:e1:00");
    uint32_t g;

    setDevices({&dev_c1});                   /* e1 removed mid-reset */
    EXPECT_EQ(gate(0, &g), VRTD_RET_OK); EXPECT_EQ(g, 0u);
    EXPECT_EQ(gate(1, &g), VRTD_RET_NOEXIST);

    setDevices({&dev_c1, &dev_e1});          /* e1 re-appended at the end */
    EXPECT_EQ(gate(0, &g), VRTD_RET_OK); EXPECT_EQ(g, 0u);  /* still c1 */
    EXPECT_EQ(gate(1, &g), VRTD_RET_OK); EXPECT_EQ(g, 1u);  /* still e1 */
}

TEST_F(AccessGateTest, OtherJobsBoardUnreachable) {
    access_list_add(&client->access, "0000:e1:00");   /* job holds e1 only */
    uint32_t g;
    EXPECT_EQ(gate(0, &g), VRTD_RET_OK); EXPECT_EQ(g, 0u);  /* e1 */
    for (uint32_t d : {1u, 2u, 0xffffffffu}) {
        EXPECT_EQ(gate(d, &g), VRTD_RET_NOEXIST) << d;
    }
    /* Every device-carrying opcode goes through the same check. */
    for (uint16_t op = 0; op <= VRTD_REQ_ATTACH_ACCESS; ++op) {
        if (access_opcode_classify(op) != ACCESS_OPCODE_DEV_NUMBER) continue;
        EXPECT_EQ(gate(1, &g, op), VRTD_RET_NOEXIST) << op;
    }
}

TEST_F(AccessGateTest, NoAttachSeesNothing) {
    uint32_t g;
    EXPECT_EQ(gate(0, &g), VRTD_RET_NOEXIST);
}

TEST_F(AccessGateTest, ShortBodyRejected) {
    access_list_add(&client->access, "0000:c1:00");
    uint32_t g;
    EXPECT_EQ(gate(0, &g, VRTD_REQ_GET_DEVICE_INFO, 2), VRTD_RET_BAD_REQUEST);
}

TEST_F(AccessGateTest, UnclassifiedOpcodeRefused) {
    access_list_add(&client->access, "0000:c1:00");
    uint32_t g;
    EXPECT_EQ(gate(0, &g, VRTD_REQ_ATTACH_ACCESS + 1), VRTD_RET_BAD_REQUEST);
    EXPECT_EQ(gate(0, &g, 0xffff), VRTD_RET_BAD_REQUEST);
    cfg.require_access_node = false;   /* option off: gate leaves it to dispatch */
    EXPECT_EQ(gate(0, &g, 0xffff), VRTD_RET_OK);
}

TEST_F(AccessGateTest, DisabledLeavesNumbersAlone) {
    cfg.require_access_node = false;
    uint32_t g;
    EXPECT_EQ(gate(1, &g), VRTD_RET_OK); EXPECT_EQ(g, 1u);
    EXPECT_EQ(gate(5, &g), VRTD_RET_OK); EXPECT_EQ(g, 5u);
}

TEST_F(AccessGateTest, FreezeOnFirstNonAttachRequest) {
    uint32_t g;
    EXPECT_EQ(gate(0, &g, VRTD_REQ_ATTACH_ACCESS, 1), VRTD_RET_OK);
    EXPECT_FALSE(client->access_frozen);
    EXPECT_EQ(gate(0, &g, VRTD_REQ_GET_NUM_DEVICES, 1), VRTD_RET_OK);
    EXPECT_TRUE(client->access_frozen);
}

TEST_F(AccessGateTest, RescanNotTranslatedEvenIfSlotZeroIsOffBus) {
    access_list_add(&client->access, "0000:c1:00");
    setDevices({&dev_e1});                    /* c1 (local 0) removed from the bus */
    auto *h = reinterpret_cast<struct vrtd_req_header *>(client->inb);
    struct vrtd_req_device_hotplug_op op {};
    op.dev_number = 0;
    op.op = VRTD_DEVICE_HOTPLUG_OP_RESCAN;
    h->opcode = VRTD_REQ_DEVICE_HOTPLUG_OP;
    h->size = sizeof(op);
    std::memcpy(client->inb + sizeof(*h), &op, sizeof(op));
    EXPECT_EQ(client_access_gate(client.get(), h), VRTD_RET_OK);

    /* Other hotplug ops on the missing board still answer NOEXIST. */
    op.op = VRTD_DEVICE_HOTPLUG_OP_REMOVE;
    std::memcpy(client->inb + sizeof(*h), &op, sizeof(op));
    EXPECT_EQ(client_access_gate(client.get(), h), VRTD_RET_NOEXIST);

    /* A connection with no board may not rescan. */
    client->access.count = 0;
    op.op = VRTD_DEVICE_HOTPLUG_OP_RESCAN;
    std::memcpy(client->inb + sizeof(*h), &op, sizeof(op));
    EXPECT_EQ(client_access_gate(client.get(), h), VRTD_RET_NOEXIST);
}
