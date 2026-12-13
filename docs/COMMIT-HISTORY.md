# Project notes

Bu dosya, projedeki gerçek belgelerden alınmış tek satırlık notları içerir.

1. postmarketOS for the Samsung Galaxy Tab S7 FE Wi-Fi (SM-T733)
2. A reproducible, source-verified port of postmarketOS to `gts7fewifi`, with
3. KDE Plasma Mobile as the primary UI and Phosh as an alternative.
4. Work in progress — not ready for daily use.** Nothing here has been
5. flashed or tested on hardware. Do not install it unless you understand the
6. risks and have a reliable recovery method.
7. Hardware status: UNTESTED.** Nothing in this repository has been booted on
8. a real SM-T733. The kernel, device tree and package sources were verified by
9. downloading them, checking their pinned SHA-512 hashes, applying every patch
10. and compiling the DTBs on an x86_64 host. Boot, display, touch, Wi-Fi,
11. Bluetooth, audio, suspend and installation still require testing on hardware.
12. See [docs/06-compatibility.md](docs/06-compatibility.md).
13. What is in the box
14. Path | Purpose |
15. `packaging/device-samsung-gts7fewifi/` | pmaports device package (deviceinfo, cmdline, Phosh config) |
16. `packaging/linux-samsung-gts7fewifi/` | Mainline Linux 7.2.2 kernel package + 18 patches + DTS |
17. `packaging/firmware-samsung-gts7fewifi/` | WPSS, ADSP and FT8203 touch firmware from the stock dump |
18. `scripts/` | Host check, pinned pmbootstrap/pmaports setup, build, Odin tar, TWRP ZIP wrapper, source verification |
19. `installer/twrp/` | Guarded TWRP sideload wrapper |
20. `docs/` | Research, boot chain, build, install, recovery, compatibility, known issues |
21. 1. Check the host (read-only)
22. scripts/00-check-host.sh
23. 2. Install a pinned pmbootstrap in build/venv
24. scripts/10-setup-pmbootstrap.sh
25. 3. Create build/pmaports with the three local packages
26. scripts/20-prepare-pmaports.sh
27. 4. Build rootfs + stock recovery ZIP (needs sudo for chroots)
28. scripts/30-build.sh
29. 5. Create a Download Mode tar (boot + vendor_boot only)
30. scripts/40-make-odin-tar.sh
31. 6. Create the guarded TWRP sideload ZIP
32. scripts/50-patch-recovery-zip.sh
33. 7. Verify every source hash (and optionally rebuild DTBs)
34. scripts/90-verify-sources.py --apply
35. The build produces `build/out/pmos-samsung-gts7fewifi.zip`,
36. `build/out/pmos-samsung-gts7fewifi-twrp.zip` and
37. `build/out/odin/samsung-gts7fewifi-odin.tar`.
38. The one thing you must understand
39. This device uses **Android GKI boot header v3**. The kernel is in `boot.img`,
40. but the initramfs and the device tree are in `vendor_boot.img`. Flashing only
41. `boot.img` (what the stock postmarketOS recovery installer does) cannot boot.
42. This port therefore:
43. disables DPMS/suspend and handles the shared power/volume key with a
44. backlight-only daemon (see [docs/10-panel-and-keys.md](docs/10-panel-and-keys.md)),
45. builds both images with `boot-deploy` (header v3 is supported there),
46. flashes both in the guarded TWRP ZIP,
47. creates an Odin tar with both images.
48. The stock recovery installer repartitions `userdata` and **destroys Android
49. userdata**. There is no tested non-destructive dual-boot layout for this
50. device. The wrapper refuses to run without a confirmation file.
51. Sources and attribution
52. This is a new port, not official postmarketOS support. It is based on the
53. out-of-tree work of Daniel Ha (`DH0516`) and the mainline SM7325 community:
54. Port packages: <https://gitlab.nura.eco/DH0516/pmaports> branch
55. `add-samsung-gts7fewifi-mainline`
56. Kernel: <https://github.com/sc7280-mainline/linux> tag `v7.2.2-sc7280`
57. Wiki notes: <https://wiki.nura.eco/wiki/Samsung_Galaxy_Tab_S7_FE_Wi-Fi_(samsung-gts7fewifi)>
58. Downstream fallback kernel: <https://github.com/Bush-cat/android_kernel_samsung_sm7325>
59. branch `lineage-22.1-gts7fewifi`
60. TWRP device tree: <https://github.com/Bush-cat/android_device_samsung_gts7fewifi-twrp>
61. See [docs/01-research.md](docs/01-research.md) for the evidence trail and
62. [docs/09-verification-log.md](docs/09-verification-log.md) for what was
63. actually executed on this host.
64. Read [docs/04-install-internal-storage.md](docs/04-install-internal-storage.md)
65. and [docs/08-recovery.md](docs/08-recovery.md) before flashing. Back up
66. `boot`, `vendor_boot`, `dtbo`, `persist`, `efs` and your data first. Never
67. flash a PIT, bootloader or stock firmware automatically.
68. Phase 1 — Research and feasibility report
69. Date: 2026-12-12
70. Device: Samsung Galaxy Tab S7 FE Wi-Fi, model SM-T733, codename `gts7fewifi`
71. This report records what was verified, how it was verified, and what remains
72. unproven. It deliberately separates **host-verified facts** from **upstream
73. claims** and **untested assumptions**.
74. 1. Target hardware
75. Item | Value | Evidence |
76. Model | SM-T733 (Wi-Fi only) | Samsung product name / LineageOS device tree |
77. Codename | `gts7fewifi` | kernel DTS, TWRP tree, pmaports branch |
78. Android product | `gts7fewifixx` | stock dump / LineageOS tree |
79. SoC | Qualcomm SM7325 (Snapdragon 778G 5G), "Yupik" | kernel DTS compatible `qcom,sm7325`, stock DTB |
80. CPU | 4× Cortex-A78 + 4× Cortex-A55 | SM7325 platform |
81. GPU | Adreno 642L | SM7325 platform |
82. Display | 12.4" TFT, 2560×1600 | LineageOS/TWRP device tree, DTS panel node |
83. Panel/touch | Samsung `gts7fe-ft8203` panel; FocalTech FT8203 touch | `add-gts7fewifi-dts.patch`, stock dump firmware |
84. Stylus | Wacom W9021 (S Pen) | DTS `wacom,w9021`, `gts7fewifi-w9021-pen.patch` |
85. Audio | 2× Cirrus CS35L45 + SM5714 fuel gauge | DTS, kernel patches |
86. RAM | 4 GB | device specification |
87. Storage | 64 / 128 / 256 GB UFS 2.2 + microSD | device specification |
88. Battery | 10,090 mAh | device specification |
89. Shipped Android | 11 → 14 | Samsung firmware history |
90. The exact panel model string is not asserted here beyond the compatible
91. string used by the kernel (`samsung,gts7fe-ft8203`); the panel driver is a
92. mainline addition in `gts7fewifi-panel-ft8203.patch`.
93. 2. Is there an existing postmarketOS port?
94. There is **no** `device-samsung-gts7fewifi` or `linux-samsung-gts7fewifi` in
95. the official pmaports tree at the pinned commit used by this repo. This is a
96. There is a real, out-of-tree port by Daniel Ha (`DH0516`) on the project's
97. <https://gitlab.nura.eco/DH0516/pmaports> branch
98. `add-samsung-gts7fewifi-mainline`, last commit
99. `50c6db7a5d6ba4a4317f6550319418ff508df24b` (2026-10-04).
100. It contains `device-samsung-gts7fewifi`, `linux-samsung-gts7fewifi` (mainline
101. 7.2.2) and `firmware-samsung-gts7fewifi`.
102. The wiki page below documents a related 5.4.254 downstream port and its known
103. <https://wiki.nura.eco/wiki/Samsung_Galaxy_Tab_S7_FE_Wi-Fi_(samsung-gts7fewifi)>
104. Neither source is official postmarketOS support. This repository treats the
105. `DH0516` packages as the starting point, not as proof that the device works.
106. Note: on 2026-12-12 `gitlab.postmarketos.org` redirected to
107. `gitlab.nura.eco`; the package and wiki naming still uses postmarketOS.
108. 3. Boot chain
109. The device uses **Android GKI boot header version 3** (verified in the TWRP
110. `BoardConfig.mk` and in the stock image sizes):
111. S-Boot (Samsung bootloader, locked/unlocked)
112. └─ boot.img         header v3: kernel Image, cmdline, no initramfs
113. └─ vendor_boot.img  header v3: initramfs (vendor_ramdisk) + DTB + cmdline
114. └─ dtbo.img         board overlays (not modified by this port)
115. └─ vbmeta.img       AVB metadata (must be disabled for custom boot)
116. Consequences:
117. 1. **Both `boot.img` and `vendor_boot.img` must be flashed.** Flashing only
118. `boot.img` leaves the stock initramfs in place and cannot boot pmOS.
119. 2. `boot-deploy` (the tool behind `postmarketos-mkinitfs`) supports header v3
120. and writes `vendor_boot.img` next to `boot.img` in `/boot`. The pinned
121. pmaports ships `boot-deploy` 0.25.0; its `create_bootimg()` header 3/4 path
122. was inspected and the 0.25.0 tarball SHA-512 matches the pmaports APKBUILD.
123. 3. The mainline kernel **embeds its own DTB** into the kernel image via
124. `gts7fewifi-builtin-dtb.patch` (`pmos_dtb.o`). The `vendor_boot.img` DTB is
125. the **stock Samsung DTB** (`sboot-vendor-boot.dtb`), used by the bootloader
126. and by the kernel's `pmos_reserve_from_bl()` reserved-memory handoff. This
127. is intentional, not a packaging mistake.
128. 4. Samsung devices do not expose fastboot. Flashing is done in Download Mode
129. with Odin4 (primary) or heimdall (experimental). `pmbootstrap flasher`
130. refuses header v3 with `heimdall-bootimg`; that is why this repo ships its
131. own flashing scripts instead of relying on `pmbootstrap flasher`.
132. 4. Partition map (verified sizes)
133. From `Bush-cat/android_device_samsung_gts7fewifi-twrp` `BoardConfig.mk` and
134. `recovery.fstab`:
135. Partition | Size (bytes) | Size | Role |
136. : | ---: | --- |
137. `boot` | 100,663,296 | 96 MiB | GKI v3 kernel |
138. `vendor_boot` | 69,206,016 | 66 MiB | GKI v3 initramfs + DTB |
139. `dtbo` | 25,165,824 | 24 MiB | board overlays |
140. `recovery` | 101,584,896 | ~96.9 MiB | TWRP |
141. `super` | 8,325,693,440 | ~7.75 GiB | dynamic system/vendor/product/odm |
142. `userdata` | remainder | — | Android data; proposed pmOS rootfs |
143. `metadata`, `misc`, `persist`, `efs`, `modem` | device-specific | — | not touched by this port |
144. The pmOS installer creates a nested **msdos** table inside `userdata`:
145. `pmOS_boot` (ext2/ext4, 256 MiB) + `pmOS_root` (ext4, rest). This is the
146. standard postmarketOS recovery-installer layout and it **destroys Android
147. 5. Kernel choice
148. Candidate | Status |
149. Downstream Samsung 5.4.254-qgki (`Bush-cat/android_kernel_samsung_sm7325`, branch `lineage-22.1-gts7fewifi`) | Real, verified tree. Requires Samsung's GKI module set, vendor_boot packing and a large out-of-tree patch stack. Not packaged here. |
150. Mainline 7.2.2 (`sc7280-mainline/linux`, tag `v7.2.2-sc7280`) + 18 patches | Chosen. Real package exists; every patch applies cleanly; DTB compiles; full kernel build attempted. |
151. Generic ARM64 image | Rejected. Does not boot on this device and violates the requirement. |
152. The mainline choice is a deliberate deviation from the original
153. "downstream first" plan: a maintained mainline package with display, touch,
154. audio, Wi-Fi and GPU work already exists, while the downstream path would
155. require reconstructing Samsung's GKI module/vendor_boot pipeline. The
156. downstream tree remains documented as a fallback in
157. [docs/07-known-issues.md](07-known-issues.md).
158. 6. Sideload / installer feasibility
159. Path | Verdict |
160. `pmbootstrap install --android-recovery-zip` | Works as designed: builds a TWRP ZIP with a chroot installer. It only flashes `boot.img` and repartitions `userdata`. |
161. Stock ZIP on this device | **Insufficient**: no `vendor_boot.img` flash, so header v3 cannot boot. |
162. Guarded TWRP ZIP (`scripts/50-patch-recovery-zip.sh`) | Implemented. Adds model check, confirmation file, backups, `vendor_boot` flash and rollback. **Untested on hardware.** |
163. Odin tar (`scripts/40-make-odin-tar.sh`) | Implemented. Contains `boot.img` + `vendor_boot.img` only. **Untested on hardware.** |
164. Non-destructive dual boot | **Not feasible** with the stock installer. Would need a custom rootfs location, bootloader support and a lot of testing. Not attempted. |
165. 7. Source provenance (pinned)
166. Source | Pin | Verified |
167. Kernel tarball | `v7.2.2-sc7280`, SHA-512 `17fde188…80769b` | downloaded, hash matches |
168. 18 kernel patches | SHA-512 in `packaging/linux-…/APKBUILD` | all apply with `patch -p1` |
169. Kernel config | SHA-512 `431f55bf…0902` | `olddefconfig` + `dtbs` succeeded |
170. Stock vendor DTB | SHA-512 `b9e64e7a…e0e7b` | hash matches |
171. Firmware dump | commit `165e766e…cd6f` | every file hash matches |
172. ADSP/WPSS archive | commit `1ecfa9fe…94aa` | hash matches |
173. pmbootstrap | `50ced16d…bbfd` (2026-12-02) | pinned by script |
174. pmaports | `e29cf33e…075b` (2026-12-12) | pinned by script |
175. The stock dump host migrated from GitLab to cgit; the original
176. `/-/raw/<commit>/<path>` URLs in the upstream APKBUILD now return 404. This
177. port uses the working `plain/<path>?id=<commit>` form and re-verified all
178. hashes. See `docs/09-verification-log.md`.
179. 8. Risks and unresolved issues
180. 1. **No hardware access.** Nothing has been booted. Display, touch, Wi-Fi,
181. Bluetooth, audio, suspend and the installer are unverified.
182. 2. **Suspend/DPMS.** The wiki reports suspend reboots and that any
183. `FBIOBLANK`/DPMS event kills the panel until reboot. This repo disables
184. automatic blank/dim/suspend through `powerdevilrc` and handles screen off
185. with backlight brightness 0. See [docs/10-panel-and-keys.md](10-panel-and-keys.md).
186. 3. **Power key.** Reported to share an input line with volume-down; may need a
187. userspace/input quirk.
188. 4. **SDE shutdown panic.** Reported possible on shutdown; not addressed.
189. 5. **AVB/vbmeta.** Custom boot requires a disabled/patched vbmeta. TWRP
190. installations usually already have this; a stock device does not.
191. 6. **Download Mode tools.** Heimdall support for SM7325 is unproven; Odin4 is
192. the documented path. Neither is bundled here.
193. 7. **Installer rollback.** The wrapper restores `boot`/`vendor_boot` if the
194. stock installer returns non-zero, but it cannot roll back a repartitioned
195. `userdata`. The backup is for the boot chain, not user data.
196. 8. **soc-qcom dependency.** The device package pulls the generic `soc-qcom`
197. package, which includes modem helpers. This is harmless on a Wi-Fi-only
198. tablet but adds packages.
199. 9. Phase 1 conclusion
200. The port is **buildable and structurally sound**, but **not hardware-proven**.
