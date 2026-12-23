# CatchyOS FTP throughput benchmark

Measured on 2026-12-23: PowerFTP 1.25 (build 32) versus FileZilla 3.72.1 and
WinSCP 6.7.1 over plain FTP.

![FTP throughput comparison](catchyos_ftp_benchmark.png)

## Test environment

- Source: Windows 10 host, 192.168.1.135.
- Target: CatchyOS PC (Steam Deck), 192.168.1.104, running vsftpd 3.0.5.
- Protocol: FTP (plain), passive mode, binary transfers.
- Test root: `/Documents/PowerFTP_benchmark_20261223` (temporary; removed after the tests).
- PowerFTP was measured through its `TTransferQueue` transfer engine, which is the
  same transfer path used by the app. FileZilla and WinSCP ran as their Windows clients.
- Timestamp preservation was disabled for WinSCP (`-nopreservetime`); FileZilla already had
  it disabled. CatchyOS's vsftpd 3.0.5 crashes its child process
  (`500 OOPS: child died`) on a timestamp-setting MDTM command after upload. The file
  still completes, but the client can report a spurious failure.
- 2-3 runs per client, scenario and direction; medians are reported below.

## Datasets

| Scenario | Payload |
| --- | --- |
| Large file | 128 MiB, 1 file |
| Many tiny files | 1,000 x 4 KiB, 3.9 MiB |
| Nested folder and file | 62 x 64 KiB in 30 folders, 3.9 MiB |

## Results

Median transfer time (seconds) and payload throughput (MiB/s).

| Scenario | Client | Upload | Download |
| --- | --- | ---: | ---: |
| Large file (128 MiB) | PowerFTP | 5.92 s / 21.62 MiB/s | 9.03 s / 14.17 MiB/s |
| | FileZilla | 5.96 s / 21.49 MiB/s | 8.95 s / 14.30 MiB/s |
| | WinSCP | 6.06 s / 21.14 MiB/s | 8.39 s / 15.26 MiB/s |
| Many tiny files (1,000 x 4 KiB) | PowerFTP | 22.53 s / 0.173 MiB/s | 17.06 s / 0.229 MiB/s |
| | FileZilla | 11.52 s / 0.339 MiB/s | 12.45 s / 0.314 MiB/s |
| | WinSCP | 21.43 s / 0.182 MiB/s | 21.32 s / 0.183 MiB/s |
| Nested folder/file (62 files, 30 folders) | PowerFTP | 2.14 s / 1.811 MiB/s | 3.65 s / 1.062 MiB/s |
| | FileZilla | 1.95 s / 1.991 MiB/s | 1.55 s / 2.498 MiB/s |
| | WinSCP | 2.42 s / 1.604 MiB/s | 2.79 s / 1.387 MiB/s |

File rates for the folder cases:

| Scenario | Client | Upload files/s | Download files/s |
| --- | --- | ---: | ---: |
| Many tiny files | PowerFTP | 44.4 | 58.6 |
| | FileZilla | 86.8 | 80.3 |
| | WinSCP | 46.7 | 46.9 |
| Nested folder/file | PowerFTP | 29.0 | 17.0 |
| | FileZilla | 31.9 | 40.0 |
| | WinSCP | 25.7 | 22.2 |

## Observations

- Large file: all three are effectively tied. PowerFTP is competitive with FileZilla and WinSCP.
- Many tiny files: FileZilla is about twice as fast as PowerFTP and WinSCP.
- Nested folder/file: FileZilla is fastest. PowerFTP upload is close, but PowerFTP download
  is slower than both alternatives.
- WinSCP's many-tiny-files upload had one 33.76 s run; its median was 21.43 s. Run ranges
  are in the summary CSV.

## Files

- [catchyos_ftp_benchmark.png](catchyos_ftp_benchmark.png) - comparison chart.
- [catchyos_ftp_benchmark_summary.csv](catchyos_ftp_benchmark_summary.csv) - medians,
  ranges, payload bytes and file rates.
- [catchyos_ftp_benchmark_runs.csv](catchyos_ftp_benchmark_runs.csv) - every measured run.
