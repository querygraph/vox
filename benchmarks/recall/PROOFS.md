# Cost of the additional proofs

[Protocol and interpretation](../../VOX_BENCHMARKS.md#v7-proof-cost)

Each cell gives the minimum and median of six trials. The ratio
is the median of the six right-to-left ratios within the same
round. The range gives their minimum and maximum. Lower is better.
Every trial starts with an empty AnTT cache and checks both kernels.

## [First comparison](../0.3.0/linux-proof-cost.json)

| Jobs | Phase | Measure | V6 | V7 | Ratio | Range |
| ---: | --- | --- | ---: | ---: | ---: | --- |
| 1 | elaborate | Elapsed s | 13.95 / 16.70 | 13.03 / 15.85 | 0.970 | 0.664–1.194 |
| 1 | elaborate | CPU s | 13.72 / 16.24 | 12.93 / 15.79 | 0.977 | 0.664–1.231 |
| 1 | elaborate | Peak MiB | 97.66 / 97.98 | 98.16 / 98.48 | 1.004 | 1.002–1.008 |
| 1 | replay | Elapsed s | 2.06 / 3.51 | 1.66 / 2.32 | 0.525 | 0.432–2.248 |
| 1 | replay | CPU s | 2.03 / 3.19 | 1.63 / 2.29 | 0.538 | 0.431–2.222 |
| 1 | replay | Peak MiB | 22.60 / 22.78 | 23.22 / 23.44 | 1.025 | 1.022–1.049 |
| 8 | elaborate | Elapsed s | 12.39 / 14.44 | 13.35 / 17.19 | 1.025 | 0.775–1.625 |
| 8 | elaborate | CPU s | 15.22 / 17.64 | 16.28 / 20.94 | 1.115 | 0.825–1.535 |
| 8 | elaborate | Peak MiB | 138.22 / 139.91 | 139.43 / 140.02 | 1.002 | 0.995–1.013 |
| 8 | replay | Elapsed s | 0.95 / 2.97 | 1.24 / 2.08 | 0.674 | 0.340–1.992 |
| 8 | replay | CPU s | 2.02 / 5.65 | 2.34 / 3.02 | 0.609 | 0.351–1.718 |
| 8 | replay | Peak MiB | 41.31 / 44.08 | 35.95 / 40.91 | 0.940 | 0.751–1.143 |

## [Repeat](../0.3.0/linux-proof-repeat.json)

| Jobs | Phase | Measure | V6 | V7 | Ratio | Range |
| ---: | --- | --- | ---: | ---: | ---: | --- |
| 1 | elaborate | Elapsed s | 13.80 / 19.32 | 12.69 / 18.57 | 0.967 | 0.857–1.272 |
| 1 | elaborate | CPU s | 13.78 / 19.30 | 12.68 / 18.47 | 0.967 | 0.850–1.272 |
| 1 | elaborate | Peak MiB | 97.75 / 97.95 | 98.59 / 98.66 | 1.007 | 1.005–1.011 |
| 1 | replay | Elapsed s | 2.16 / 3.09 | 1.89 / 3.37 | 0.842 | 0.591–1.722 |
| 1 | replay | CPU s | 2.15 / 3.06 | 1.88 / 3.28 | 0.839 | 0.593–1.726 |
| 1 | replay | Peak MiB | 22.70 / 22.87 | 23.46 / 23.57 | 1.031 | 1.019–1.042 |
| 8 | elaborate | Elapsed s | 9.68 / 16.89 | 7.77 / 17.93 | 1.014 | 0.774–1.082 |
| 8 | elaborate | CPU s | 13.26 / 22.41 | 11.31 / 24.61 | 1.014 | 0.853–1.176 |
| 8 | elaborate | Peak MiB | 137.34 / 139.29 | 139.55 / 140.03 | 1.003 | 0.993–1.027 |
| 8 | replay | Elapsed s | 0.57 / 1.80 | 0.55 / 1.75 | 0.980 | 0.593–1.158 |
| 8 | replay | CPU s | 1.94 / 3.60 | 1.89 / 4.19 | 1.145 | 0.528–1.242 |
| 8 | replay | Peak MiB | 37.91 / 43.15 | 41.67 / 46.64 | 1.082 | 0.877–1.326 |

## [V7 against itself](../0.3.0/linux-proof-noise.json)

| Jobs | Phase | Measure | First | Second | Ratio | Range |
| ---: | --- | --- | ---: | ---: | ---: | --- |
| 1 | elaborate | Elapsed s | 10.27 / 13.27 | 8.73 / 13.05 | 1.068 | 0.658–1.345 |
| 1 | elaborate | CPU s | 10.27 / 13.27 | 8.71 / 13.03 | 1.068 | 0.662–1.340 |
| 1 | elaborate | Peak MiB | 98.24 / 98.75 | 98.53 / 98.66 | 0.999 | 0.995–1.006 |
| 1 | replay | Elapsed s | 1.20 / 1.76 | 1.28 / 1.62 | 1.073 | 0.676–1.154 |
| 1 | replay | CPU s | 1.19 / 1.75 | 1.26 / 1.60 | 1.070 | 0.676–1.137 |
| 1 | replay | Peak MiB | 22.78 / 23.58 | 23.29 / 23.40 | 0.996 | 0.966–1.022 |
| 8 | elaborate | Elapsed s | 6.49 / 9.74 | 5.77 / 10.11 | 1.182 | 0.482–4.967 |
| 8 | elaborate | CPU s | 9.91 / 13.54 | 9.41 / 16.23 | 1.243 | 0.559–4.605 |
| 8 | elaborate | Peak MiB | 140.15 / 140.50 | 139.27 / 140.27 | 0.998 | 0.980–1.002 |
| 8 | replay | Elapsed s | 0.50 / 0.77 | 0.47 / 0.53 | 1.053 | 0.147–4.363 |
| 8 | replay | CPU s | 1.74 / 2.02 | 1.81 / 1.99 | 1.107 | 0.274–2.661 |
| 8 | replay | Peak MiB | 44.97 / 48.86 | 37.07 / 48.77 | 0.981 | 0.764–1.097 |
