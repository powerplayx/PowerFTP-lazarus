# PowerFTP vs FileZilla: `pos` folder download comparison

Measured 2026-12-31 to 2027-01-01 against `easy2ticket.com` over plain FTP.
PowerFTP 1.32 (the successful retry transfer phase) is compared with FileZilla
3.72.1 in its default Auto mode and in Binary mode.

![PowerFTP vs FileZilla comparison chart](pos_filezilla_comparison.png)

[Open the three-page PDF report](PowerFTP-vs-FileZilla-pos-comparison.pdf)

## Test environment

- Remote folder: `/domains/cnn-distribution.com/public_html/pos`, plain FTP, passive mode.
- Two concurrent transfers, matching the default FileZilla transfer count.
- PowerFTP 1.32 downloaded into the existing `C:\xampp\htdocs\pos` on 2026-12-31.
  The 18:08:31–18:29:50 transfer phase is the successful retry; the original attempt
  had failed on a passive-connection timeout. PowerFTP 1.33, now installed, adds
  automatic retry for that failure. No fresh 1.33 benchmark was run.
- FileZilla 3.72.1 downloaded into empty temporary folders on 2027-01-01, first in
  Auto mode and then in Binary mode. Each run had one timeout and needed a manual
  retry of that file.
- PowerFTP enumerates the remote folder before transferring; FileZilla scans while it
  transfers. The timing is directional rather than a controlled speed benchmark.
- Temporary FileZilla copies were removed after verification. The PowerFTP copy remains.

## Results

| Metric | PowerFTP | FileZilla Auto | FileZilla Binary |
| --- | ---: | ---: | ---: |
| Final files / folders | 16,086 / 770 | 16,088 / 771 | 16,088 / 771 |
| Total bytes | 1,489,378,045 | 1,524,557,521 | 1,521,575,936 |
| Main-pass transfer | 21m 19s | 21m 39s | 21m 29s |
| Including manual retry | successful retry only | 24m 46s | 24m 16s |
| Transfer-phase rate | 1.16 MB/s · 12.6 files/s | 1.17 MB/s · 12.4 files/s | 1.18 MB/s · 12.5 files/s |
| Timeouts | 0 in successful retry | 1 · `bug.svg` | 1 · `heart.svg` |
| Git repository | PASS | FAIL | PASS |

## Content verification

- All 16,086 common files were present in every copy.
- FileZilla Auto changed line endings in 6,280 common files: 4,716 normalized CRLF and
  1,564 expanded every LF. Of those, 5,298 are under `.git`. The 9,806 unchanged-size
  common files all matched SHA-256. Its copy fails `git fsck` with a corrupt loose object.
- FileZilla Binary matched all 16,086 common files by SHA-256, with zero size
  differences, and passes `git fsck`. PowerFTP's copy also passes `git fsck`.
- The count difference is explained by two remote exports that appeared after the
  PowerFTP run: `export/CNN Warehouse/export_20261231_202744.zip` (32,153,428 bytes) and
  `export/CNN Warehouse/stock_20261231_202743.txt` (44,463 bytes in the Binary copy).
  FileZilla Auto's copy of that text file is 44,810 bytes from the same CRLF expansion.

Use FileZilla's **Binary** transfer type for source trees, Git repositories and
byte-exact deployments. Auto/ASCII mode is unsuitable for this folder.

## Files

- [PowerFTP-vs-FileZilla-pos-comparison.pdf](PowerFTP-vs-FileZilla-pos-comparison.pdf) —
  three-page landscape report with the chart and verification details.
- [pos_filezilla_comparison.png](pos_filezilla_comparison.png) — comparison chart.
- [pos_filezilla_metrics.csv](pos_filezilla_metrics.csv) — metrics behind the chart and tables.
- [generate_report.py](generate_report.py) — regenerates the chart, CSV and DOCX source
  for the PDF from the recorded measurements.
