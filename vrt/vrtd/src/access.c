/**
 * SPDX-License-Identifier: MIT
 */

#define _GNU_SOURCE

#include "access.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>

#define ACCESS_CLASS_DIR "slash"
#define ACCESS_NAME_PREFIX "slash_access_"

/* Lowercase, as the driver prints it. */
static bool access_bdf_is_valid(const char *s)
{
    static const char pattern[] = "hhhh:hh:hh";

    if (strlen(s) != sizeof(pattern) - 1)
        return false;
    for (size_t i = 0; i < sizeof(pattern) - 1; ++i) {
        if (pattern[i] == ':') {
            if (s[i] != ':')
                return false;
        } else if (!((s[i] >= '0' && s[i] <= '9') ||
                     (s[i] >= 'a' && s[i] <= 'f'))) {
            return false;
        }
    }
    return true;
}

int access_bdf_from_devnum(dev_t rdev, const char *sysfs_root,
                           char bdf_out[VRTD_PCI_BDF_LEN])
{
    char link[PATH_MAX];
    char target[PATH_MAX];

    int n = snprintf(link, sizeof(link), "%s/dev/char/%u:%u", sysfs_root,
                     major(rdev), minor(rdev));
    if (n < 0 || (size_t)n >= sizeof(link)) {
        errno = ENAMETOOLONG;
        return -1;
    }

    if (realpath(link, target) == NULL)
        return -1;

    /* .../slash/slash_access_<bdf> */
    char *name = strrchr(target, '/');
    if (name == NULL) {
        errno = EINVAL;
        return -1;
    }
    *name++ = '\0';
    const char *parent = strrchr(target, '/');
    parent = parent ? parent + 1 : target;

    if (strcmp(parent, ACCESS_CLASS_DIR) != 0 ||
        strncmp(name, ACCESS_NAME_PREFIX, strlen(ACCESS_NAME_PREFIX)) != 0) {
        errno = EPERM;
        return -1;
    }

    const char *bdf = name + strlen(ACCESS_NAME_PREFIX);
    if (!access_bdf_is_valid(bdf)) {
        errno = EINVAL;
        return -1;
    }

    snprintf(bdf_out, VRTD_PCI_BDF_LEN, "%s", bdf);
    return 0;
}

int access_bdf_from_fd(int fd, const char *sysfs_root,
                       char bdf_out[VRTD_PCI_BDF_LEN])
{
    struct stat st;

    /* O_PATH skips the device-cgroup check on open. */
    int flags = fcntl(fd, F_GETFL);
    if (flags == -1)
        return -1;
    if (flags & O_PATH) {
        errno = EPERM;
        return -1;
    }

    if (fstat(fd, &st) == -1)
        return -1;
    if (!S_ISCHR(st.st_mode)) {
        errno = EPERM;
        return -1;
    }

    return access_bdf_from_devnum(st.st_rdev, sysfs_root, bdf_out);
}

int access_list_add(struct access_list *list, const char *bdf)
{
    uint32_t pos = 0;

    while (pos < list->count) {
        int c = strcmp(list->bdf[pos], bdf);
        if (c == 0)
            return 0;
        if (c > 0)
            break;
        ++pos;
    }

    if (list->count == ACCESS_MAX_BOARDS) {
        errno = ENOSPC;
        return -1;
    }

    memmove(list->bdf[pos + 1], list->bdf[pos],
            (size_t)(list->count - pos) * sizeof(list->bdf[0]));
    snprintf(list->bdf[pos], VRTD_PCI_BDF_LEN, "%s", bdf);
    list->count++;
    return 0;
}

int access_list_index_of(const struct access_list *list, const char *bdf)
{
    for (uint32_t i = 0; i < list->count; ++i) {
        if (strcmp(list->bdf[i], bdf) == 0)
            return (int)i;
    }
    return -1;
}

#pragma GCC diagnostic push
#pragma GCC diagnostic error "-Wswitch"
enum access_opcode_class access_opcode_classify(uint16_t opcode)
{
    /* No default, so -Wswitch flags an opcode that is not classified yet. */
    switch ((enum vrtd_opcode)opcode) {
    case VRTD_REQ_GET_NUM_DEVICES:       /* connection-local count */
    case VRTD_REQ_GET_DEVICE_BY_BDF:     /* answers only attached boards */
    case VRTD_REQ_CFGMEM_PROGRAM_STATUS: /* scoped to the owning connection */
    case VRTD_REQ_ATTACH_ACCESS:
        return ACCESS_OPCODE_NO_DEVICE;
    case VRTD_REQ_GET_DEVICE_INFO:
    case VRTD_REQ_GET_BAR_INFO:
    case VRTD_REQ_GET_BAR_FD:
    case VRTD_REQ_QDMA_GET_INFO:
    case VRTD_REQ_QDMA_QPAIR_ADD:
    case VRTD_REQ_QDMA_QPAIR_OP:
    case VRTD_REQ_QDMA_QPAIR_GET_FD:
    case VRTD_REQ_DESIGN_WRITE:
    case VRTD_REQ_CLOCK_OP:
    case VRTD_REQ_BUFFER_OPEN:
    case VRTD_REQ_BUFFER_CLOSE:
    case VRTD_REQ_DEVICE_HOTPLUG_OP:
    case VRTD_REQ_GET_SENSOR_INFO:
    case VRTD_REQ_BUFFER_OPEN_RAW:
    case VRTD_REQ_CFGMEM_PROGRAM:
    case VRTD_REQ_CFGMEM_PROGRAM_START:
    case VRTD_REQ_SET_SHELL_STATE:
        return ACCESS_OPCODE_DEV_NUMBER;
    }
    return ACCESS_OPCODE_UNKNOWN;
}
#pragma GCC diagnostic pop
