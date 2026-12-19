# Paired histogram results

For repeated counts, keep the pool alive. At eight jobs on Linux the
shared pool finished sixteen balanced passes in 39.5% of the previous
time. The grouped loop with fresh workers took 94.9%. The worker
lifetime made the larger difference. At one job the callback runs
inline in both versions. There is no consistent reuse benefit.

## How to read these measurements

- **0.1** is the original `Histogram.Fresh`. **Fresh** uses the
  grouped scan from [8f42302](https://github.com/querygraph/vox/tree/8f42302dfcb3a9804fd12c0344d543a78e7b5dcd).
  **Pool** uses that same library with `Histogram.count_with_pool`.
  Both fresh versions use identical driver source. The pool driver
  moves pool creation and shutdown around the loop. Every call still
  allocates its own tables.
- Each process reads one 16 MiB file, counts it sixteen times and
  prints all 256 bins on every pass. Balanced has equal numbers of
  every byte, hot repeats one byte and binary mixes zeroes and ones
  from a reproducible seed. The OxCaml grain is 65,536 bytes.
- The two time columns give minimum / median **milliseconds**.
  Time and Ins. are medians of paired right / left ratios for wall
  time and instructions retired. Each cell starts with one warmup
  pair, then twelve pairs in alternating order. Each comparison has
  its own samples. The instruction counter covers the process and
  was available only on macOS.
- RSS gives median peak memory in MiB, left / right. Alloc. gives
  median OCaml allocation in KiB, left / right, in a separate,
  fully sampled single pass including worker startup. That pass
  charges all setup costs to one call. A dash means unavailable.
- The first three tables time the count loop including worker setup,
  shutdown and formatting. The remaining tables include process
  launch, input and all output. C++ uses four independent tables per
  leaf. Rattle uses one. Both run a recursive fork and join for each
  pass. The final two tables compare the same worker lifetimes on
  Linux. Every timed process must produce every expected count.
- The 36 logical processors on the Intel Mac share 18 physical cores.
  The x86-64 Linux VM has eight virtual CPUs and shares the host.
  The sessions ran separately under normal concurrent load. Do not
  treat small changes in wall time as stable speedups.

[Replay instructions](README.md#paired-applications) ·
[macOS pairs](../0.2.0/macos-race.json) ·
[Linux pairs](../0.2.0/linux-race.json) ·
[Linux fresh applications](../0.2.0/linux-applications.json)

## Changing only the scan and scheduler interface

| Host | Jobs | Input | 0.1 | Fresh | Time | Ins. | RSS | Alloc. |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| macOS | 1 | Balanced | 333.7 / 356.8 | 316.5 / 349.7 | 0.971 | 0.949 | 23.7 / 23.6 | 536.2 / 536.2 |
| macOS | 1 | Hot | 540.7 / 575.2 | 494.6 / 516.1 | 0.908 | 0.949 | 23.7 / 23.7 | 536.2 / 536.2 |
| macOS | 1 | Binary | 385.1 / 463.1 | 390.9 / 439.8 | 0.950 | 0.949 | 23.6 / 23.6 | 536.2 / 536.2 |
| macOS | 8 | Balanced | 87.3 / 103.5 | 90.6 / 109.9 | 1.033 | 0.955 | 33.0 / 33.0 | 546.8 / 546.8 |
| macOS | 8 | Hot | 104.4 / 107.4 | 101.3 / 105.0 | 0.975 | 0.951 | 32.7 / 32.7 | 546.8 / 546.8 |
| macOS | 8 | Binary | 97.4 / 104.2 | 86.3 / 99.6 | 0.957 | 0.950 | 32.8 / 32.8 | 546.8 / 546.8 |
| macOS | 36 | Balanced | 132.5 / 157.6 | 128.3 / 137.1 | 0.910 | 0.954 | 36.1 / 35.9 | 562.6 / 562.6 |
| macOS | 36 | Hot | 133.6 / 181.0 | 137.1 / 190.3 | 1.039 | 0.961 | 36.6 / 36.4 | 562.6 / 562.6 |
| macOS | 36 | Binary | 136.9 / 159.9 | 141.3 / 169.0 | 0.997 | 0.952 | 36.1 / 36.0 | 562.6 / 562.6 |
| Linux | 1 | Balanced | 522.6 / 734.0 | 443.4 / 521.6 | 0.769 | — | 26.0 / 26.0 | 536.2 / 536.2 |
| Linux | 1 | Hot | 590.7 / 671.8 | 578.9 / 599.8 | 0.892 | — | 26.0 / 26.0 | 536.2 / 536.2 |
| Linux | 1 | Binary | 463.8 / 530.6 | 402.5 / 469.6 | 0.925 | — | 26.0 / 26.0 | 536.2 / 536.2 |
| Linux | 8 | Balanced | 276.8 / 303.2 | 253.0 / 289.3 | 0.949 | — | 31.0 / 31.1 | 546.8 / 546.8 |
| Linux | 8 | Hot | 221.0 / 310.2 | 280.5 / 302.3 | 1.026 | — | 31.1 / 31.1 | 546.8 / 546.8 |
| Linux | 8 | Binary | 285.2 / 313.8 | 280.7 / 295.0 | 0.954 | — | 31.0 / 31.0 | 546.8 / 546.8 |

## Reusing workers on the same grouped loop

| Host | Jobs | Input | Fresh | Pool | Time | Ins. | RSS | Alloc. |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| macOS | 1 | Balanced | 330.1 / 390.3 | 302.9 / 355.7 | 0.936 | 1.000 | 23.6 / 23.7 | 536.2 / 536.8 |
| macOS | 1 | Hot | 468.9 / 494.9 | 455.3 / 503.8 | 1.058 | 1.000 | 23.7 / 23.7 | 536.2 / 536.8 |
| macOS | 1 | Binary | 345.5 / 481.7 | 341.1 / 390.2 | 1.015 | 1.000 | 23.6 / 23.7 | 536.2 / 536.8 |
| macOS | 8 | Balanced | 77.7 / 97.6 | 48.8 / 64.8 | 0.681 | 0.977 | 32.5 / 28.5 | 546.8 / 548.8 |
| macOS | 8 | Hot | 90.6 / 97.9 | 71.3 / 76.5 | 0.788 | 0.979 | 32.7 / 28.6 | 546.8 / 548.8 |
| macOS | 8 | Binary | 78.4 / 92.0 | 57.4 / 64.8 | 0.688 | 0.973 | 32.9 / 28.6 | 546.8 / 548.8 |
| macOS | 36 | Balanced | 110.7 / 147.7 | 31.9 / 55.8 | 0.327 | 0.891 | 36.3 / 32.2 | 562.6 / 570.4 |
| macOS | 36 | Hot | 122.3 / 142.1 | 35.7 / 41.8 | 0.294 | 0.878 | 36.2 / 32.4 | 562.6 / 570.4 |
| macOS | 36 | Binary | 113.2 / 146.0 | 34.2 / 51.0 | 0.331 | 0.887 | 36.3 / 32.4 | 562.6 / 570.4 |
| Linux | 1 | Balanced | 359.5 / 431.3 | 391.0 / 453.1 | 1.051 | — | 26.0 / 26.0 | 536.2 / 536.8 |
| Linux | 1 | Hot | 560.6 / 696.4 | 608.9 / 758.9 | 1.030 | — | 26.0 / 26.0 | 536.2 / 536.8 |
| Linux | 1 | Binary | 354.9 / 503.9 | 460.7 / 516.0 | 1.039 | — | 26.0 / 26.0 | 536.2 / 536.8 |
| Linux | 8 | Balanced | 259.2 / 318.0 | 111.2 / 129.1 | 0.414 | — | 31.0 / 30.4 | 546.8 / 548.8 |
| Linux | 8 | Hot | 286.6 / 313.7 | 130.0 / 136.2 | 0.447 | — | 31.0 / 30.4 | 546.8 / 548.8 |
| Linux | 8 | Binary | 273.9 / 364.6 | 126.5 / 138.3 | 0.394 | — | 30.9 / 30.2 | 546.8 / 548.8 |

## Changing both the loop and worker lifetime

| Host | Jobs | Input | 0.1 | Pool | Time | Ins. | RSS | Alloc. |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| macOS | 1 | Balanced | 333.6 / 401.4 | 300.0 / 348.0 | 0.867 | 0.949 | 23.7 / 23.7 | 536.2 / 536.8 |
| macOS | 1 | Hot | 524.4 / 604.7 | 470.2 / 505.2 | 0.911 | 0.949 | 23.7 / 23.7 | 536.2 / 536.8 |
| macOS | 1 | Binary | 374.7 / 421.8 | 341.2 / 384.9 | 0.918 | 0.949 | 23.6 / 23.7 | 536.2 / 536.8 |
| macOS | 8 | Balanced | 73.0 / 91.3 | 49.4 / 62.0 | 0.648 | 0.926 | 32.8 / 28.6 | 546.8 / 548.8 |
| macOS | 8 | Hot | 92.2 / 108.6 | 68.0 / 78.4 | 0.685 | 0.924 | 33.1 / 28.6 | 546.8 / 548.8 |
| macOS | 8 | Binary | 80.3 / 100.3 | 55.2 / 65.7 | 0.667 | 0.927 | 33.1 / 28.6 | 546.8 / 548.8 |
| macOS | 36 | Balanced | 113.4 / 142.6 | 32.0 / 51.2 | 0.339 | 0.849 | 36.4 / 32.2 | 562.6 / 570.4 |
| macOS | 36 | Hot | 122.3 / 152.3 | 36.3 / 57.5 | 0.429 | 0.822 | 36.5 / 32.3 | 562.6 / 570.4 |
| macOS | 36 | Binary | 125.7 / 134.6 | 34.6 / 37.0 | 0.285 | 0.841 | 36.4 / 32.3 | 562.6 / 570.4 |
| Linux | 1 | Balanced | 487.7 / 634.1 | 519.3 / 601.9 | 0.874 | — | 26.0 / 26.0 | 536.2 / 536.8 |
| Linux | 1 | Hot | 636.9 / 709.8 | 571.9 / 621.6 | 0.868 | — | 26.0 / 25.9 | 536.2 / 536.8 |
| Linux | 1 | Binary | 498.0 / 600.5 | 527.2 / 603.6 | 0.995 | — | 26.0 / 26.0 | 536.2 / 536.8 |
| Linux | 8 | Balanced | 306.0 / 443.5 | 113.6 / 154.3 | 0.395 | — | 31.1 / 30.4 | 546.8 / 548.8 |
| Linux | 8 | Hot | 297.8 / 326.7 | 133.6 / 144.9 | 0.435 | — | 31.1 / 30.4 | 546.8 / 548.8 |
| Linux | 8 | Binary | 278.4 / 297.6 | 109.0 / 119.7 | 0.394 | — | 31.0 / 30.2 | 546.8 / 548.8 |

## Complete process against C++

| Host | Jobs | Input | C++ | Pool | Time | Ins. | RSS |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| macOS | 1 | Balanced | 231.4 / 246.6 | 357.8 / 398.4 | 1.602 | 2.896 | 16.8 / 23.7 |
| macOS | 1 | Hot | 258.4 / 279.4 | 540.2 / 566.5 | 2.052 | 2.900 | 16.8 / 23.7 |
| macOS | 1 | Binary | 256.1 / 281.5 | 410.2 / 472.5 | 1.647 | 2.898 | 16.8 / 23.7 |
| macOS | 8 | Balanced | 87.9 / 97.4 | 112.8 / 121.4 | 1.275 | 2.877 | 17.2 / 28.6 |
| macOS | 8 | Hot | 89.1 / 97.8 | 119.4 / 133.4 | 1.376 | 2.877 | 17.1 / 28.6 |
| macOS | 8 | Binary | 83.7 / 92.9 | 102.5 / 114.8 | 1.311 | 2.879 | 17.2 / 28.5 |
| macOS | 36 | Balanced | 78.8 / 92.8 | 86.3 / 103.4 | 1.125 | 2.671 | 17.8 / 32.3 |
| macOS | 36 | Hot | 89.6 / 101.4 | 86.8 / 104.1 | 1.030 | 2.620 | 17.8 / 32.3 |
| macOS | 36 | Binary | 86.6 / 95.8 | 90.3 / 99.0 | 1.031 | 2.629 | 17.8 / 32.2 |
| Linux | 1 | Balanced | 243.1 / 257.2 | 429.6 / 465.1 | 1.812 | — | 19.1 / 25.9 |
| Linux | 1 | Hot | 262.6 / 289.7 | 600.3 / 637.4 | 2.208 | — | 19.2 / 25.9 |
| Linux | 1 | Binary | 241.3 / 269.8 | 443.1 / 504.5 | 1.937 | — | 19.2 / 25.9 |
| Linux | 8 | Balanced | 94.6 / 119.5 | 138.0 / 147.3 | 1.243 | — | 19.4 / 30.4 |
| Linux | 8 | Hot | 113.5 / 124.5 | 157.8 / 173.8 | 1.390 | — | 19.5 / 30.2 |
| Linux | 8 | Binary | 120.2 / 135.3 | 158.5 / 169.1 | 1.276 | — | 19.4 / 30.2 |

## Complete process against Rattle

| Host | Jobs | Input | Rattle | Pool | Time | Ins. | RSS |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| Linux | 1 | Balanced | 234.2 / 257.3 | 412.3 / 514.7 | 1.928 | — | 16.1 / 25.9 |
| Linux | 1 | Hot | 623.7 / 676.3 | 585.6 / 794.1 | 0.977 | — | 16.1 / 25.9 |
| Linux | 1 | Binary | 356.1 / 394.9 | 430.9 / 529.5 | 1.291 | — | 16.1 / 25.9 |
| Linux | 8 | Balanced | 118.7 / 124.5 | 139.4 / 151.4 | 1.234 | — | 16.2 / 30.1 |
| Linux | 8 | Hot | 188.6 / 198.5 | 169.7 / 175.7 | 0.885 | — | 16.2 / 30.2 |
| Linux | 8 | Binary | 143.6 / 157.8 | 147.4 / 160.3 | 0.995 | — | 16.2 / 30.2 |

## Complete process with fresh workers against C++

| Host | Jobs | Input | C++ | Fresh | Time | Ins. | RSS |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| Linux | 1 | Balanced | 213.5 / 248.5 | 362.3 / 409.1 | 1.687 | — | 19.1 / 25.9 |
| Linux | 1 | Hot | 260.8 / 290.6 | 576.4 / 727.1 | 2.417 | — | 19.2 / 25.9 |
| Linux | 8 | Balanced | 98.4 / 145.0 | 266.6 / 303.7 | 2.565 | — | 19.4 / 31.1 |
| Linux | 8 | Hot | 106.9 / 113.8 | 317.5 / 338.7 | 2.916 | — | 19.4 / 31.0 |

## Complete process with fresh workers against Rattle

| Host | Jobs | Input | Rattle | Fresh | Time | Ins. | RSS |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| Linux | 1 | Balanced | 233.0 / 248.1 | 380.7 / 426.5 | 1.681 | — | 16.1 / 25.9 |
| Linux | 1 | Hot | 598.8 / 656.3 | 598.1 / 716.2 | 1.103 | — | 16.1 / 25.9 |
| Linux | 8 | Balanced | 119.3 / 129.5 | 265.5 / 316.6 | 2.296 | — | 16.2 / 31.0 |
| Linux | 8 | Hot | 179.7 / 203.5 | 332.2 / 339.8 | 1.689 | — | 16.2 / 30.9 |
