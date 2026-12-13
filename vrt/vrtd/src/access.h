/**
 * SPDX-License-Identifier: MIT
 */

/**
 * @file access.h
 * @brief Per-connection board visibility from passed access-node fds.
 *
 * With `require-access-node`, a connection sees only the boards whose
 * /dev/slash/access node it opened and passed (VRTD_REQ_ATTACH_ACCESS), so
 * device cgroups and file permissions decide board access. Its device number
 * i is the i-th attached board in BDF order; the list is frozen at the first
 * non-attach request, so numbers do not change while connected.
 */

#ifndef VRTD_ACCESS_H
#define VRTD_ACCESS_H

#include <stdbool.h>
#include <stdint.h>
#include <sys/types.h>

#include "vrtd/wire.h"

/** The driver's SLASH_MAX_CARDS. */
#define ACCESS_MAX_BOARDS 16

/** BDFs a connection may use, sorted and unique. */
struct access_list {
    char bdf[ACCESS_MAX_BOARDS][VRTD_PCI_BDF_LEN];
    uint32_t count;
};

/**
 * access_bdf_from_fd() - Board BDF of an opened access-node fd from a client.
 * @sysfs_root: "/sys", or a fake tree in tests.
 *
 * Return: 0, or -1 with errno set if @fd is not an opened access node.
 */
int access_bdf_from_fd(int fd, const char *sysfs_root,
                       char bdf_out[VRTD_PCI_BDF_LEN]);

/**
 * access_bdf_from_devnum() - Resolve <sysfs_root>/dev/char/MAJ:MIN, which must
 * be .../slash/slash_access_<BDF>.
 *
 * Return: 0, or -1 with errno set.
 */
int access_bdf_from_devnum(dev_t rdev, const char *sysfs_root,
                           char bdf_out[VRTD_PCI_BDF_LEN]);

/** Return: 0 (also for a duplicate), or -1 with errno ENOSPC when full. */
int access_list_add(struct access_list *list, const char *bdf);

/** Return: connection-local number of @bdf, or -1. */
int access_list_index_of(const struct access_list *list, const char *bdf);

enum access_opcode_class {
    /** Refused when gating. */
    ACCESS_OPCODE_UNKNOWN = 0,
    /** Names no board, or is answered per connection. */
    ACCESS_OPCODE_NO_DEVICE,
    /** Body starts with a uint32_t dev_number to translate. */
    ACCESS_OPCODE_DEV_NUMBER,
};

enum access_opcode_class access_opcode_classify(uint16_t opcode);

#endif /* VRTD_ACCESS_H */
