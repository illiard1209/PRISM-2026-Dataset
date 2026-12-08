# PRISM: Application- and Process-Attributed Network Traffic Dataset

*[한국어 README](README.ko.md)*

Network traffic captured from Windows endpoints and attributed to the **application and
process that generated it**.

One pcap file per session (5-tuple flow); the directory path *is* the label.

| | |
|---|---|
| Collection period | 2026-07-10 – 2026-11-21 (33 capture days in 7 weekly blocks) |
| Monitored hosts | 8 |
| Sessions (pcap files) | 24,283,714 |
| Packets | 3,075,641,918 |
| Size | 258.0 GiB (70.6 GiB compressed) |
| Application labels | 311 |
| Process labels | 298 |
| License | Data: CC BY 4.0 / Code: MIT |

> **The data is not stored in this git repository.** At 24.3 M files / 258 GiB a clone is
> not feasible, so the compressed archives are distributed as **GitHub Release assets**.
> → Download them from [Releases](../../releases/latest).

### What changed in v2.0.0

v1.0.0 covered the first block only (2026-07-10 – 07-12). v2.0.0 adds six more weekly
blocks and one more monitored host:

- The 2026-07-10 – 07-12 sessions are **byte-identical to v1.0.0**; they are only re-packed
  under the new common root `PRISM_2026/`.
- The anonymization mapping of v1.0.0 is kept unchanged and only **extended**: every address
  that appears in v1 maps to the same pseudonym in v2 (see [Anonymization](#anonymization)).
- A new monitored host, `10.0.0.8`, participates from 2026-10-27 on.
- View trees are now split per day (`PRISM_views_<day>.tar.zst`) and the manifests ship as a
  separate archive, so any subset of days can be downloaded on its own.

v1.0.0 remains available on the Releases page.

## Weekly blocks

| Block | Days | Hosts | Sessions | Session archives |
|---|---|---|---|---|
| Week 2 | 2026-07-10 – 07-12 | 7 | 1,320,366 | 4 files, 3.56 GiB |
| Week 3 | 2026-07-20 – 07-24 | 7 | 2,143,661 | 6 files, 6.46 GiB |
| Week 4 | 2026-07-27 – 07-31 | 7 | 2,691,833 | 7 files, 6.71 GiB |
| Week 5 | 2026-10-27 – 10-31 | 8 | 6,510,020 | 10 files, 13.83 GiB |
| Week 6 | 2026-11-03 – 11-07 | 8 | 3,928,459 | 9 files, 10.07 GiB |
| Week 7 | 2026-11-10 – 11-14 | 8 | 3,656,656 | 9 files, 11.78 GiB |
| Week 8 | 2026-11-17 – 11-21 | 8 | 4,032,719 | 27 files, 16.90 GiB |

Block names follow the paper. There is no capture between 2026-08-01 and 2026-10-26.

## Getting the data

```bash
./scripts/download.sh                    # everything: download + verify SHA-256 + extract
./scripts/download.sh W5 W6              # whole weekly blocks
./scripts/download.sh 2026.11.03         # single days
NO_VIEWS=1 ./scripts/download.sh W8      # sessions only, skip the view trees
```

To do it by hand, download the files you need from the Releases page and verify them:

```bash
sha256sum -c --ignore-missing SHA256SUMS
for f in PRISM_sessions_*.tar.zst; do tar -I zstd -xf "$f"; done
for f in PRISM_views_*.tar.zst;    do tar -I zstd -xf "$f"; done   # only after the sessions
tar -I zstd -xf PRISM_manifests.tar.zst
```

| Asset | Count | Contents |
|---|---|---|
| `PRISM_sessions_<day>[_partN].tar.zst` | 72 | Session pcaps of one day (≤ 2 GiB each) |
| `PRISM_views_<day>.tar.zst` | 33 | That day's `byproduct/` and `byproduct_process/` trees |
| `PRISM_manifests.tar.zst` | 1 | `byproduct*.manifest.tsv` for all days (0.35 GiB) |
| `SHA256SUMS` | 1 | Checksums of all of the above |

Every archive extracts under the same root (`PRISM_2026/`), so they merge into a single tree.
Days larger than the 2 GiB per-file limit on Release assets are split into parts by
monitored host (or by application directory for the largest hosts); each part extracts
independently.

The view archives consist of relative symlinks into `sessions/`, so the session archives of
the same day must be extracted **first**.

## Directory layout

The same sessions are offered from **three perspectives**. Only `sessions/` holds real pcap
files; the other two are relative symlinks into it and cost no extra disk space.

```
PRISM_2026/
├── sessions/                     # (1) original collection layout — real files
│   └── 2026.<MM>.<DD>/
│       ├── 10.0.0.<N>/           #     anonymized monitored host (N = 1..8)
│       │   └── <application>/    #     application name or <process>.exe
│       │       ├── [<sub-process>.exe/]
│       │       └── [<service|domain>/]
│       │           └── <PROTO>_<ip>_<port>__<ip>_<port>[__<ts>].pcap
│       └── _exp_summary.json     #     per-day, per-host label statistics (Weeks 2–4)
├── byproduct/                    # (2) application view (311 labels)
│   └── 2026.<MM>.<DD>/<application>/[...]/*.pcap
├── byproduct_process/            # (3) process view (298 labels)
│   └── 2026.<MM>.<DD>/<process>.exe/[...]/*.pcap
├── byproduct.manifest.tsv        # view path ↔ session path mapping
└── byproduct_process.manifest.tsv
```

| View | Top-level directory = label | Labels | Notes |
|---|---|---|---|
| `sessions/` | (split per host) | — | As collected. Use for per-host analysis |
| `byproduct/` | Application | 311 | Hosts merged; `.exe` stripped from the top-level entry only |
| `byproduct_process/` | Process | 298 | Hosts merged; child processes of multi-process apps lifted to the top level |

The paper's experiments use `byproduct/` (application classification) and
`byproduct_process/` (process classification).

Filenames encode the 5-tuple. When the same 5-tuple recurs, a capture timestamp
(`YYYYMMDD_HHMMSS_mmm`) is appended to disambiguate. Where a view tree would produce a
filename collision, identical files are merged and differing ones keep a `__dupN.pcap`
suffix (2,360 cases).

> **On filesystems without symlink support** (Windows, some network shares) the two view
> trees may break. Rebuild them as real files from the manifests:
> ```bash
> python3 scripts/materialize_views.py PRISM_2026 --mode hardlink
> ```
> `--mode copy` also works but costs an extra 258 GiB per view. On the same filesystem,
> `hardlink` behaves exactly like real files at no extra cost. If only some days were
> downloaded, add `--skip-missing`.

## Anonymization

**Every IPv4 address belonging to the collecting institution's range was deterministically
replaced** before release, applied consistently to directory names, file names, and packet
IPv4 headers.

| | Replaced with |
|---|---|
| 8 monitored hosts | `10.0.0.1` – `10.0.0.8` |
| 291 other internal hosts | `10.9.<s>.<h>` |

- **Bijective (1:1)** — distinct addresses never collapse into one, so per-host aggregation
  and flow correlation remain possible.
- **Consistent with v1.0.0** — the v1 mapping is a subset of the v2 mapping. A host has the
  same pseudonym on every day of the release.
- **/24 subnet structure preserved** — peers that shared a /24 in the original still share
  a `10.9.<s>.0/24`.
- The monitored hosts were deliberately *not* kept in their original subnet; they were
  moved to a separate block so that the data subjects' network position is not disclosed.
- **The reverse mapping table is not published.**

Addresses outside that range (external Internet services, RFC 1918 private addresses) were
left untouched. Payloads, TLS SNI, DNS query names, ports, timestamps, and all
application/process labels are **exactly as captured**.

Verification on the released tree: all 3,075,641,918 packets were re-read and **zero
residual institutional addresses** were found, in packet headers or in path names.

## Capture characteristics (read before analysis)

- **Link layer**: Ethernet. MAC addresses were already zeroed to `00:00:00:00:00:00` at
  collection time, so no L2 information exists.
- **Protocols**: 100 % IPv4, TCP and UDP only. No IPv6, VLAN, ARP, ICMP, or IP fragmentation.
- **Many TCP/UDP checksums are invalid.** This is a checksum-offload artifact of the
  original capture, not a result of anonymization — the anonymization preserves each
  packet's valid/invalid checksum status exactly (IPv4 header checksums are all valid).
  Analyses relying on checksum validation should account for this.
- **Snaplen truncation**: many packets have `frame.cap_len < frame.len`.
- **Minimum-session filter**: applications with fewer sessions than the threshold
  (default 10) were excluded at collection time. For Weeks 2–4 see `excluded_apps` in
  `_exp_summary.json`.
- **Non-`.exe` buckets excluded**: `System` and `unknown` traffic that cannot be attributed
  to a specific process (1,181,978 sessions) was excluded from the release, so every
  published session carries a label.
- **Damaged captures removed**: 76 pcap files whose last record was cut off during collection
  were removed.
- **Label set changes over time**: applications appear and disappear between weekly blocks
  (new software installed, software no longer used). Not every label occurs in every block.

## Preprocessing

The dataset ships raw per-session pcap files, so you are free to build whatever
preprocessing your model needs. Labels live in the directory path, so no separate label
file is required — use the top-level directory name under `byproduct/` (application) or
`byproduct_process/` (process) directly as the class.

Preprocessing code for the three models used in the paper (2D CNN, ET-BERT, XGBoost) will
be released separately once cleaned up. Each model's input representation and settings are
described in Section 4.1 of the paper.

## Citation

```bibtex
@dataset{prism2026,
  title  = {PRISM: Application- and Process-Attributed Network Traffic Dataset},
  year   = {2026},
  note   = {KNOM Review, Vol.29, No.1},
  url    = {https://github.com/illiard1209/PRISM-2026-Dataset}
}
```

## License

- **Dataset**: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) — free to use,
  redistribute, and adapt, including commercially, with attribution.
- **Code** (`scripts/`): MIT — see [`LICENSE-CODE`](LICENSE-CODE).

The data is anonymized but originates from real user activity. Do not attempt to
re-identify individual hosts or users.
