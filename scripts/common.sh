#!/bin/sh
# Shared, pinned versions for the SM-T733 postmarketOS port.
# Sourced by the other scripts; do not execute directly.

# postmarketOS's GitLab instance currently redirects to gitlab.nura.eco.
PMBOOTSTRAP_REPO="https://gitlab.nura.eco/postmarketOS/pmbootstrap.git"
PMBOOTSTRAP_COMMIT="50ced16d4766c4c5c4f7bfdd48076ad36d67bbfd"   # 2026-12-02

PMAPORTS_REPO="https://gitlab.nura.eco/nura/pmaports.git"
PMAPORTS_COMMIT="e29cf33e0cd035da201c836a8426b9b8369f075b"     # 2026-12-12

DEVICE="samsung-gts7fewifi"
DEVICE_MODEL="SM-T733"
DEVICE_PRODUCT="gts7fewifi"
KERNEL_FLAVOR="samsung-gts7fewifi"
VENDOR_BOOT_MAX=69206016
BOOT_MAX=100663296
DTBO_MAX=25165824
