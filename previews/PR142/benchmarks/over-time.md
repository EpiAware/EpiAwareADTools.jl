# Performance over time

How `EpiAwareADTools`'s benchmark suites have moved across recent revisions: an overall summary across the package first, then one section per suite.

## Summary

Each benchmark suite's headline timing across recent revisions.

| Suite        | Median ratio | Trend | Status |
|:------------ |:------------:|:-----:|:------:|
| Baseline     |     1.0      |   →   |   ok   |
| Hooks        |     1.0      |   →   |   ok   |
| AD gradients |     n/a      |   →   |  n/a   |
| time_to_load |     1.0      |   →   |   ok   |

_Ratio: latest vs oldest shown revision (1.00 = no change, higher = slower/larger). ⚠ reg = at/above the regression threshold._

![Overall benchmark trend](overall_trend.png)

_Tables below show the most recent 5 revisions, columns labelled by commit date._

## Baseline

### Time

| Benchmark     |     v0.2.3      |     v0.2.2      |     v0.2.1      |     v0.2.0      | c09070014c23d2... |
|:------------- |:---------------:|:---------------:|:---------------:|:---------------:|:-----------------:|
| Beta/ccdf     |  11.1 ± 4.8 μs  |  11.4 ± 4.8 μs  |  11.1 ± 4.8 μs  |  11.1 ± 4.8 μs  |   15.4 ± 4.7 μs   |
| Beta/cdf      |   11 ± 4.9 μs   |  11.4 ± 4.9 μs  |  11.1 ± 4.9 μs  |    11 ± 5 μs    |   15.2 ± 4.9 μs   |
| Beta/logccdf  |  12.8 ± 4.7 μs  |  13.2 ± 4.9 μs  |  12.8 ± 4.9 μs  |  12.8 ± 4.9 μs  |    17 ± 4.9 μs    |
| Beta/logcdf   |  13.1 ± 4.6 μs  |  13.5 ± 4.8 μs  |  13.1 ± 4.8 μs  |   13 ± 4.9 μs   |  17.2 ± 0.65 μs   |
| Beta/pdf      | 5.62 ± 0.021 μs | 5.59 ± 0.02 μs  | 5.58 ± 0.02 μs  | 5.59 ± 0.02 μs  |  5.58 ± 0.02 μs   |
| Gamma/ccdf    | 2.93 ± 0.011 μs |   3 ± 1.6 μs    | 2.94 ± 0.011 μs | 2.94 ± 0.01 μs  |  2.94 ± 0.02 μs   |
| Gamma/cdf     | 2.93 ± 0.011 μs | 2.94 ± 0.019 μs | 2.94 ± 0.011 μs | 2.94 ± 0.011 μs |  2.94 ± 0.02 μs   |
| Gamma/logccdf | 4.72 ± 0.02 μs  | 4.79 ± 0.03 μs  | 4.76 ± 0.021 μs | 4.75 ± 0.02 μs  |  4.75 ± 0.04 μs   |
| Gamma/logcdf  | 4.53 ± 0.011 μs | 4.54 ± 0.03 μs  | 4.53 ± 0.02 μs  | 4.54 ± 0.031 μs |  4.53 ± 0.07 μs   |
| Gamma/pdf     | 2.93 ± 0.011 μs |  2.96 ± 1.8 μs  | 2.94 ± 0.01 μs  | 2.93 ± 0.02 μs  |  2.93 ± 0.011 μs  |

### Memory

| Benchmark     |        v0.2.3        |        v0.2.2        |        v0.2.1        |        v0.2.0        |  c09070014c23d2...   |
|:------------- |:--------------------:|:--------------------:|:--------------------:|:--------------------:|:--------------------:|
| Beta/ccdf     | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/cdf      | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/logccdf  | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/logcdf   | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/pdf      | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/ccdf    | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/cdf     | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/logccdf | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/logcdf  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/pdf     | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |

## Hooks

### Time

| Benchmark                            |      v0.2.3      |      v0.2.2      |      v0.2.1      |      v0.2.0      | c09070014c23d2... |
|:------------------------------------ |:----------------:|:----------------:|:----------------:|:----------------:|:-----------------:|
| Beta/ccdf_ad_safe                    |  8.76 ± 3.5 μs   |  11.8 ± 3.8 μs   |  11.5 ± 3.6 μs   |  11.5 ± 3.6 μs   |    11.1 ± 3 μs    |
| Beta/cdf_ad_safe                     |  8.46 ± 3.7 μs   |  11.8 ± 3.5 μs   |  11.5 ± 3.5 μs   |  11.6 ± 3.6 μs   |   11.1 ± 3.3 μs   |
| Beta/logccdf_ad_safe                 |   10 ± 3.5 μs    |   13 ± 3.4 μs    |  12.7 ± 3.1 μs   |  12.9 ± 3.4 μs   |   12.5 ± 3.3 μs   |
| Beta/logcdf_ad_safe                  |  9.56 ± 3.4 μs   |  12.6 ± 3.2 μs   |  12.4 ± 2.8 μs   |  12.9 ± 3.5 μs   |   12.2 ± 3.1 μs   |
| Beta/pdf_ad_safe                     |  4.27 ± 0.11 μs  |  4.11 ± 0.05 μs  |  4.32 ± 0.08 μs  |  4.2 ± 0.049 μs  |  4.09 ± 0.06 μs   |
| Gamma/ccdf_ad_safe                   |  2.23 ± 0.02 μs  | 2.18 ± 0.021 μs  | 2.22 ± 0.039 μs  | 2.25 ± 0.031 μs  |  2.11 ± 0.02 μs   |
| Gamma/cdf_ad_safe                    | 2.17 ± 0.011 μs  | 2.09 ± 0.019 μs  |  2.16 ± 0.03 μs  |  2.2 ± 0.02 μs   |  2.06 ± 0.021 μs  |
| Gamma/logccdf_ad_safe                | 3.82 ± 0.031 μs  |  3.79 ± 0.05 μs  |  3.9 ± 0.04 μs   | 3.91 ± 0.061 μs  |  3.86 ± 0.08 μs   |
| Gamma/logcdf_ad_safe                 |  3.48 ± 0.03 μs  |  3.62 ± 0.03 μs  | 3.63 ± 0.011 μs  | 3.52 ± 0.021 μs  |  3.48 ± 0.04 μs   |
| Gamma/pdf_ad_safe                    |  2.19 ± 0.02 μs  |  2.22 ± 0.03 μs  |  2.24 ± 0.02 μs  | 2.24 ± 0.031 μs  |  2.15 ± 0.031 μs  |
| Normal (fall-through)/cdf_ad_safe    | 0.932 ± 0.01 μs  | 0.912 ± 0.01 μs  | 0.952 ± 0.021 μs | 0.931 ± 0.001 μs | 0.902 ± 0.011 μs  |
| Normal (fall-through)/logcdf_ad_safe | 2.46 ± 0.029 μs  |  2.46 ± 0.02 μs  |  2.44 ± 0.02 μs  | 2.42 ± 0.021 μs  |  2.31 ± 0.02 μs   |
| Normal (fall-through)/pdf_ad_safe    | 0.391 ± 0.001 μs | 0.391 ± 0.001 μs |  0.39 ± 0.01 μs  | 0.391 ± 0.011 μs |  0.381 ± 0.01 μs  |
| _beta_cdf/broadcast                  |   8.4 ± 3.6 μs   |  11.3 ± 3.2 μs   |  11.7 ± 3.7 μs   |  11.3 ± 3.4 μs   |   11.1 ± 2.6 μs   |
| _beta_cdf/scalar                     |  0.06 ± 0.01 μs  |  0.06 ± 0.01 μs  |   0.06 ± 0 μs    | 0.06 ± 0.009 μs  |  0.06 ± 0.01 μs   |
| _gamma_cdf/broadcast                 |  2.15 ± 0.02 μs  |  2.05 ± 0.03 μs  |  2.17 ± 0.03 μs  |  2.14 ± 0.02 μs  |  2.12 ± 0.03 μs   |
| _gamma_cdf/scalar                    |    20 ± 0 ns     |    20 ± 0 ns     |    20 ± 0 ns     |    20 ± 0 ns     |     20 ± 0 ns     |

### Memory

| Benchmark                            |        v0.2.3        |        v0.2.2        |        v0.2.1        |        v0.2.0        |  c09070014c23d2...   |
|:------------------------------------ |:--------------------:|:--------------------:|:--------------------:|:--------------------:|:--------------------:|
| Beta/ccdf_ad_safe                    | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/cdf_ad_safe                     | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/logccdf_ad_safe                 | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/logcdf_ad_safe                  | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| Beta/pdf_ad_safe                     | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/ccdf_ad_safe                   | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/cdf_ad_safe                    | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/logccdf_ad_safe                | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/logcdf_ad_safe                 | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Gamma/pdf_ad_safe                    | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Normal (fall-through)/cdf_ad_safe    | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Normal (fall-through)/logcdf_ad_safe | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| Normal (fall-through)/pdf_ad_safe    | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| _beta_cdf/broadcast                  | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB | 0.09 k allocs: 14 kB |
| _beta_cdf/scalar                     |    0  allocs: 0 B    |    0  allocs: 0 B    |    0  allocs: 0 B    |    0  allocs: 0 B    |    0  allocs: 0 B    |
| _gamma_cdf/broadcast                 | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  | 2  allocs: 0.906 kB  |
| _gamma_cdf/scalar                    |    0  allocs: 0 B    |    0  allocs: 0 B    |    0  allocs: 0 B    |    0  allocs: 0 B    |    0  allocs: 0 B    |

## AD gradients

### Time

| Benchmark                                                        | v0.2.3 | v0.2.2 | v0.2.1 | v0.2.0 |  c09070014c23d2...  |
|:---------------------------------------------------------------- |:------:|:------:|:------:|:------:|:-------------------:|
| logcdf_ad_safe Skellam/Mooncake reverse                          |        |        |        |        |  0.0682 ± 0.004 ms  |
| ccdf_ad_safe Skellam/ReverseDiff (tape)                          |        |        |        |        |     27 ± 0.9 μs     |
| logccdf_ad_safe location-scale TDist/Mooncake forward            |        |        |        |        |    20.4 ± 1.3 μs    |
| nondifferentiable captured value/ForwardDiff                     |        |        |        |        |   0.32 ± 0.13 μs    |
| primal_distribution left-truncated window/ReverseDiff (compiled) |        |        |        |        |   2.78 ± 0.29 μs    |
| _t_cdf direct/ForwardDiff                                        |        |        |        |        |   0.951 ± 0.02 μs   |
| logccdf_ad_safe GeneralizedGamma/Mooncake reverse                |        |        |        |        |   13.6 ± 0.89 μs    |
| ccdf_ad_safe Beta/Mooncake forward                               |        |        |        |        |   11.7 ± 0.57 μs    |
| _gamma_cdf direct/Enzyme forward                                 |        |        |        |        |   3.93 ± 0.13 μs    |
| cdf_ad_safe location-scale TDist/ForwardDiff                     |        |        |        |        |   2.74 ± 0.05 μs    |
| pdf_ad_safe GeneralizedGamma/ForwardDiff                         |        |        |        |        |   1.26 ± 0.02 μs    |
| logcdf_ad_safe LogNormal/Mooncake reverse                        |        |        |        |        |    12.2 ± 1.1 μs    |
| pdf_ad_safe LogNormal/Mooncake reverse                           |        |        |        |        |    17.6 ± 3.2 μs    |
| pdf_ad_safe Beta/ReverseDiff (tape)                              |        |        |        |        |   14.5 ± 0.73 μs    |
| logcdf_ad_safe Skellam/ReverseDiff (compiled)                    |        |        |        |        |   26.9 ± 0.55 μs    |
| logcdf_ad_safe Gamma/ReverseDiff (tape)                          |        |        |        |        |   4.22 ± 0.66 μs    |
| ad_eltype seeds a differentiable buffer/Enzyme reverse           |        |        |        |        |   0.07 ± 0.01 μs    |
| ad_eltype seeds a differentiable buffer/Mooncake forward         |        |        |        |        |   4.08 ± 0.57 μs    |
| ccdf_ad_safe Gamma/Enzyme forward                                |        |        |        |        |     4.69 ± 2 μs     |
| logccdf_ad_safe Weibull/ReverseDiff (tape)                       |        |        |        |        |    4.1 ± 0.6 μs     |
| ccdf_ad_safe Beta/ReverseDiff (compiled)                         |        |        |        |        |   7.53 ± 0.48 μs    |
| pdf_ad_safe GeneralizedGamma/Enzyme forward                      |        |        |        |        |   4.63 ± 0.12 μs    |
| logsumexp_stream geometric/ForwardDiff                           |        |        |        |        |   1.37 ± 0.02 μs    |
| _t_cdf direct/ReverseDiff (tape)                                 |        |        |        |        |   2.75 ± 0.36 μs    |
| _skellam_cdf direct (k &gt;= 0)/Mooncake reverse                 |        |        |        |        |    11.1 ± 0.5 μs    |
| pdf_ad_safe Beta/ForwardDiff                                     |        |        |        |        |   0.871 ± 0.12 μs   |
| logccdf_ad_safe Weibull/Mooncake forward                         |        |        |        |        |   5.58 ± 0.75 μs    |
| nondifferentiable array argument/Mooncake reverse                |        |        |        |        |    3.7 ± 0.67 μs    |
| ccdf_ad_safe Gamma/Mooncake forward                              |        |        |        |        |    7.58 ± 0.5 μs    |
| cdf_ad_safe Weibull/Enzyme reverse                               |        |        |        |        |   0.23 ± 0.031 μs   |
| cdf_ad_safe Gamma/Enzyme reverse                                 |        |        |        |        |   1.04 ± 0.03 μs    |
| logcdf_ad_safe LogNormal/ReverseDiff (compiled)                  |        |        |        |        |   9.19 ± 0.65 μs    |
| nondifferentiable wrapped term/ReverseDiff (tape)                |        |        |        |        |   0.621 ± 0.04 μs   |
| logcdf_ad_safe location-scale TDist/ReverseDiff (compiled)       |        |        |        |        |      21 ± 1 μs      |
| logccdf_ad_safe Skellam/Mooncake reverse                         |        |        |        |        | 0.0686 ± 0.0039 ms  |
| logcdf_ad_safe TDist/Mooncake forward                            |        |        |        |        |   11.8 ± 0.65 μs    |
| cdf_ad_safe Gamma/ReverseDiff (tape)                             |        |        |        |        |    3.9 ± 0.64 μs    |
| logcdf_ad_safe GeneralizedGamma/Mooncake forward                 |        |        |        |        |   15.9 ± 0.86 μs    |
| cdf_ad_safe location-scale TDist/ReverseDiff (compiled)          |        |        |        |        |    21 ± 0.99 μs     |
| ccdf_ad_safe GeneralizedGamma/Enzyme forward                     |        |        |        |        |   5.59 ± 0.16 μs    |
| logcdf GeneralizedGamma/ReverseDiff (compiled)                   |        |        |        |        |    10.9 ± 0.7 μs    |
| pdf_ad_safe Gamma/Mooncake reverse                               |        |        |        |        |    22.2 ± 2.9 μs    |
| logccdf_ad_safe Beta/ReverseDiff (tape)                          |        |        |        |        |    7.29 ± 3.9 μs    |
| logcdf_ad_safe GeneralizedGamma/Enzyme forward                   |        |        |        |        |   6.27 ± 0.15 μs    |
| cdf_ad_safe LogNormal/ReverseDiff (tape)                         |        |        |        |        |   7.11 ± 0.48 μs    |
| ccdf_ad_safe Weibull/Enzyme reverse                              |        |        |        |        |   0.181 ± 0.03 μs   |
| logcdf GeneralizedGamma/ReverseDiff (tape)                       |        |        |        |        |    11 ± 0.72 μs     |
| ccdf_ad_safe Skellam/Enzyme reverse                              |        |        |        |        |   22.4 ± 0.05 μs    |
| ccdf_ad_safe GeneralizedGamma/Mooncake reverse                   |        |        |        |        |    13.7 ± 1.3 μs    |
| pdf_ad_safe Gamma/ReverseDiff (compiled)                         |        |        |        |        |   12.6 ± 0.75 μs    |
| logcdf_ad_safe TDist/Enzyme reverse                              |        |        |        |        |   2.68 ± 0.12 μs    |
| logccdf_ad_safe Skellam/Enzyme forward                           |        |        |        |        | 0.0453 ± 0.00026 ms |
| logccdf_ad_safe Gamma/Mooncake forward                           |        |        |        |        |    8.22 ± 0.6 μs    |
| _skellam_cdf direct (k &lt; 0)/Mooncake reverse                  |        |        |        |        |   12.3 ± 0.66 μs    |
| logcdf_ad_safe Weibull/ForwardDiff                               |        |        |        |        |   0.511 ± 0.01 μs   |
| nondifferentiable array argument/Mooncake forward                |        |        |        |        |   4.14 ± 0.72 μs    |
| ad_eltype seeds a differentiable buffer/Enzyme forward           |        |        |        |        |   3.69 ± 0.17 μs    |
| logcdf_ad_safe Gamma/ReverseDiff (compiled)                      |        |        |        |        |   4.22 ± 0.63 μs    |
| pdf_ad_safe Beta/ReverseDiff (compiled)                          |        |        |        |        |   14.3 ± 0.72 μs    |
| _skellam_cdf direct (k &lt; 0)/Enzyme reverse                    |        |        |        |        |   4.13 ± 0.03 μs    |
| ccdf_ad_safe Gamma/ReverseDiff (compiled)                        |        |        |        |        |    5.05 ± 0.4 μs    |
| ccdf_ad_safe TDist/ReverseDiff (tape)                            |        |        |        |        |    13 ± 0.62 μs     |
| fixed_draw pinned realisation/Enzyme reverse                     |        |        |        |        |     0.04 ± 0 μs     |
| logsumexp_stream geometric/Mooncake reverse                      |        |        |        |        |    11.8 ± 2.5 μs    |
| logccdf_ad_safe Weibull/Mooncake reverse                         |        |        |        |        |    16.5 ± 2.4 μs    |
| _skellam_cdf direct (k &lt; 0)/ReverseDiff (compiled)            |        |        |        |        |   4.64 ± 0.13 μs    |
| cdf_ad_safe Beta/ReverseDiff (compiled)                          |        |        |        |        |   6.07 ± 0.48 μs    |
| cdf_ad_safe Gamma/ForwardDiff                                    |        |        |        |        |   1.37 ± 0.13 μs    |
| _beta_cdf direct/Mooncake forward                                |        |        |        |        |   5.28 ± 0.43 μs    |
| logcdf_ad_safe location-scale TDist/ForwardDiff                  |        |        |        |        |   2.94 ± 0.42 μs    |
| logccdf_ad_safe Weibull/Enzyme reverse                           |        |        |        |        |   0.16 ± 0.009 μs   |
| logccdf_ad_safe TDist/Enzyme reverse                             |        |        |        |        |   2.69 ± 0.13 μs    |
| logccdf_ad_safe location-scale TDist/ForwardDiff                 |        |        |        |        |    2.85 ± 0.1 μs    |
| primal_distribution truncated window/Enzyme forward              |        |        |        |        |   3.81 ± 0.13 μs    |
| logsumexp_stream geometric/ReverseDiff (compiled)                |        |        |        |        |  0.068 ± 0.019 ms   |
| logcdf_ad_safe LogNormal/Enzyme reverse                          |        |        |        |        |   0.24 ± 0.01 μs    |
| logccdf_ad_safe Gamma/Enzyme forward                             |        |        |        |        |   4.85 ± 0.12 μs    |
| pdf_ad_safe Weibull/Mooncake reverse                             |        |        |        |        |     22 ± 3.6 μs     |
| ccdf_ad_safe Beta/Enzyme forward                                 |        |        |        |        |   6.31 ± 0.11 μs    |
| _gamma_cdf direct/Mooncake reverse                               |        |        |        |        |    4.3 ± 0.56 μs    |
| cdf_ad_safe GeneralizedGamma/Mooncake forward                    |        |        |        |        |     15.9 ± 1 μs     |
| logccdf_ad_safe Gamma/ReverseDiff (tape)                         |        |        |        |        |   3.97 ± 0.49 μs    |
| logccdf_ad_safe GeneralizedGamma/ForwardDiff                     |        |        |        |        |   2.45 ± 0.06 μs    |
| _skellam_cdf direct (k &gt;= 0)/Mooncake forward                 |        |        |        |        |   17.3 ± 0.43 μs    |
| pdf_ad_safe GeneralizedGamma/Mooncake forward                    |        |        |        |        |   14.5 ± 0.76 μs    |
| nondifferentiable wrapped term/ReverseDiff (compiled)            |        |        |        |        |   0.621 ± 0.04 μs   |
| cdf_ad_safe Beta/Enzyme reverse                                  |        |        |        |        |    2.7 ± 0.06 μs    |
| pdf_ad_safe LogNormal/ReverseDiff (tape)                         |        |        |        |        |   9.86 ± 0.64 μs    |
| cdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)              |        |        |        |        |   10.3 ± 0.73 μs    |
| cdf_ad_safe Skellam/Mooncake reverse                             |        |        |        |        | 0.0679 ± 0.0033 ms  |
| ccdf_ad_safe Skellam/Enzyme forward                              |        |        |        |        |   26.3 ± 0.51 μs    |
| pdf_ad_safe LogNormal/ReverseDiff (compiled)                     |        |        |        |        |   9.79 ± 0.63 μs    |
| ccdf_ad_safe LogNormal/Mooncake forward                          |        |        |        |        |   8.03 ± 0.81 μs    |
| ccdf_ad_safe Weibull/ReverseDiff (tape)                          |        |        |        |        |   4.66 ± 0.53 μs    |
| nondifferentiable wrapped term/ForwardDiff                       |        |        |        |        |   0.301 ± 0.01 μs   |
| cdf_ad_safe Skellam/Enzyme forward                               |        |        |        |        |   26.5 ± 0.55 μs    |
| pdf_ad_safe Beta/Enzyme reverse                                  |        |        |        |        |   1.86 ± 0.38 μs    |
| pdf_ad_safe GeneralizedGamma/Mooncake reverse                    |        |        |        |        |    14.5 ± 1.1 μs    |
| cdf_ad_safe LogNormal/Mooncake reverse                           |        |        |        |        |    17.3 ± 2.8 μs    |
| _t_cdf direct/Mooncake forward                                   |        |        |        |        |   6.47 ± 0.43 μs    |
| logccdf_ad_safe LogNormal/Enzyme forward                         |        |        |        |        |   3.85 ± 0.12 μs    |
| ccdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                 |        |        |        |        |   12.2 ± 0.83 μs    |
| cdf_ad_safe TDist/ForwardDiff                                    |        |        |        |        |   2.25 ± 0.02 μs    |
| logccdf_ad_safe Gamma/ReverseDiff (compiled)                     |        |        |        |        |   4.02 ± 0.58 μs    |
| logpdf Gamma at shape 1/Enzyme forward                           |        |        |        |        |   3.89 ± 0.13 μs    |
| logcdf_ad_safe Weibull/Enzyme forward                            |        |        |        |        |   3.82 ± 0.11 μs    |
| logccdf_ad_safe location-scale TDist/Enzyme forward              |        |        |        |        |   6.67 ± 0.16 μs    |
| logccdf_ad_safe Skellam/ReverseDiff (tape)                       |        |        |        |        |    27 ± 0.75 μs     |
| logcdf_ad_safe TDist/ReverseDiff (compiled)                      |        |        |        |        |   13.1 ± 0.66 μs    |
| fixed_draw pinned realisation/Mooncake forward                   |        |        |        |        |   3.89 ± 0.56 μs    |
| logccdf_ad_safe location-scale TDist/ReverseDiff (tape)          |        |        |        |        |   21.4 ± 0.97 μs    |
| ccdf_ad_safe Gamma/Enzyme reverse                                |        |        |        |        |   1.03 ± 0.011 μs   |
| logccdf_ad_safe Skellam/Enzyme reverse                           |        |        |        |        | 0.041 ± 6.1e-05 ms  |
| cdf_ad_safe Gamma/Mooncake reverse                               |        |        |        |        |     18 ± 2.4 μs     |
| logcdf_ad_safe Gamma/Mooncake reverse                            |        |        |        |        |    18.2 ± 2.5 μs    |
| cdf_ad_safe GeneralizedGamma/Mooncake reverse                    |        |        |        |        |    13.8 ± 1.2 μs    |
| logcdf_ad_safe location-scale TDist/Mooncake forward             |        |        |        |        |      20 ± 1 μs      |
| logcdf_ad_safe TDist/Mooncake reverse                            |        |        |        |        |      20 ± 4 μs      |
| ccdf_ad_safe location-scale TDist/ReverseDiff (compiled)         |        |        |        |        |   21.6 ± 0.92 μs    |
| cdf_ad_safe Skellam/ForwardDiff                                  |        |        |        |        |   22.7 ± 0.071 μs   |
| ccdf_ad_safe LogNormal/ReverseDiff (compiled)                    |        |        |        |        |    6.73 ± 0.6 μs    |
| logcdf_ad_safe TDist/ReverseDiff (tape)                          |        |        |        |        |   13.1 ± 0.68 μs    |
| nondifferentiable captured value/Mooncake forward                |        |        |        |        |   3.87 ± 0.47 μs    |
| cdf_ad_safe Skellam/Mooncake forward                             |        |        |        |        | 0.0911 ± 0.0011 ms  |
| pdf_ad_safe Gamma/Enzyme reverse                                 |        |        |        |        |   0.321 ± 0.01 μs   |
| cdf_ad_safe Weibull/ReverseDiff (compiled)                       |        |        |        |        |   5.11 ± 0.56 μs    |
| cdf_ad_safe Weibull/ReverseDiff (tape)                           |        |        |        |        |     5.28 ± 3 μs     |
| logcdf GeneralizedGamma/ForwardDiff                              |        |        |        |        |   2.19 ± 0.11 μs    |
| logsumexp_stream geometric/ReverseDiff (tape)                    |        |        |        |        |  0.0678 ± 0.019 ms  |
| nondifferentiable array argument/Enzyme reverse                  |        |        |        |        |   0.05 ± 0.001 μs   |
| pdf_ad_safe Beta/Enzyme forward                                  |        |        |        |        |   4.36 ± 0.14 μs    |
| primal_distribution truncated window/Mooncake reverse            |        |        |        |        |   13.9 ± 0.95 μs    |
| cdf_ad_safe LogNormal/Mooncake forward                           |        |        |        |        |    7.53 ± 0.6 μs    |
| ccdf_ad_safe LogNormal/ForwardDiff                               |        |        |        |        |   0.481 ± 0.12 μs   |
| logcdf_ad_safe Beta/Enzyme forward                               |        |        |        |        |   7.06 ± 0.17 μs    |
| _beta_cdf direct/ReverseDiff (tape)                              |        |        |        |        |  0.861 ± 0.031 μs   |
| _t_cdf direct/Enzyme reverse                                     |        |        |        |        |   0.651 ± 0.01 μs   |
| _skellam_cdf direct (k &lt; 0)/Mooncake forward                  |        |        |        |        |   18.9 ± 0.53 μs    |
| ccdf_ad_safe Gamma/ForwardDiff                                   |        |        |        |        |   1.35 ± 0.01 μs    |
| pdf_ad_safe Beta/Mooncake reverse                                |        |        |        |        |    23.7 ± 3.6 μs    |
| logccdf_ad_safe location-scale TDist/Mooncake reverse            |        |        |        |        |    19.1 ± 1.5 μs    |
| primal_distribution left-truncated window/Enzyme forward         |        |        |        |        |   3.87 ± 0.091 μs   |
| _beta_cdf direct/Enzyme forward                                  |        |        |        |        |   4.09 ± 0.13 μs    |
| fixed_draw pinned realisation/ReverseDiff (tape)                 |        |        |        |        |   0.641 ± 0.06 μs   |
| logccdf_ad_safe Beta/Enzyme reverse                              |        |        |        |        |   3.29 ± 0.06 μs    |
| logcdf GeneralizedGamma/Enzyme reverse                           |        |        |        |        |   2.85 ± 0.019 μs   |
| logccdf_ad_safe Gamma/Mooncake reverse                           |        |        |        |        |    18.4 ± 2.4 μs    |
| cdf_ad_safe TDist/ReverseDiff (tape)                             |        |        |        |        |   13.2 ± 0.75 μs    |
| logccdf_ad_safe Beta/ReverseDiff (compiled)                      |        |        |        |        |   6.72 ± 0.64 μs    |
| logccdf_ad_safe Weibull/Enzyme forward                           |        |        |        |        |   3.78 ± 0.13 μs    |
| logcdf_ad_safe Gamma/Enzyme forward                              |        |        |        |        |   4.96 ± 0.12 μs    |
| ccdf_ad_safe Skellam/Mooncake forward                            |        |        |        |        | 0.0916 ± 0.0013 ms  |
| ccdf_ad_safe location-scale TDist/Mooncake reverse               |        |        |        |        |    18.9 ± 1.4 μs    |
| logccdf_ad_safe TDist/Enzyme forward                             |        |        |        |        |   5.88 ± 0.13 μs    |
| primal_distribution left-truncated window/ReverseDiff (tape)     |        |        |        |        |   2.74 ± 0.27 μs    |
| _skellam_cdf direct (k &gt;= 0)/ReverseDiff (tape)               |        |        |        |        |    4.16 ± 0.1 μs    |
| primal_distribution left-truncated window/Mooncake reverse       |        |        |        |        |   10.5 ± 0.74 μs    |
| cdf_ad_safe LogNormal/ReverseDiff (compiled)                     |        |        |        |        |   7.08 ± 0.53 μs    |
| logccdf_ad_safe GeneralizedGamma/ReverseDiff (tape)              |        |        |        |        |   10.3 ± 0.52 μs    |
| logcdf GeneralizedGamma/Enzyme forward                           |        |        |        |        |   6.27 ± 0.14 μs    |
| pdf_ad_safe Weibull/Enzyme reverse                               |        |        |        |        |    0.3 ± 0.01 μs    |
| pdf_ad_safe Gamma/Mooncake forward                               |        |        |        |        |   9.09 ± 0.84 μs    |
| ccdf_ad_safe Beta/Mooncake reverse                               |        |        |        |        |    21.6 ± 3.1 μs    |
| nondifferentiable wrapped term/Mooncake reverse                  |        |        |        |        |    3.54 ± 0.5 μs    |
| ccdf_ad_safe Beta/Enzyme reverse                                 |        |        |        |        |   2.69 ± 0.07 μs    |
| cdf_ad_safe GeneralizedGamma/Enzyme reverse                      |        |        |        |        |   2.14 ± 0.011 μs   |
| cdf_ad_safe Gamma/Mooncake forward                               |        |        |        |        |    7.9 ± 0.73 μs    |
| _gamma_cdf direct/Enzyme reverse                                 |        |        |        |        |   0.29 ± 0.001 μs   |
| logcdf_ad_safe Skellam/ReverseDiff (tape)                        |        |        |        |        |   26.8 ± 0.51 μs    |
| nondifferentiable array argument/ReverseDiff (compiled)          |        |        |        |        |   0.651 ± 0.11 μs   |
| logcdf_ad_safe Beta/Mooncake forward                             |        |        |        |        |   12.1 ± 0.55 μs    |
| logcdf_ad_safe LogNormal/Mooncake forward                        |        |        |        |        |   10.7 ± 0.85 μs    |
| _beta_cdf direct/ForwardDiff                                     |        |        |        |        |   0.721 ± 0.12 μs   |
| fixed_draw pinned realisation/ForwardDiff                        |        |        |        |        |   0.31 ± 0.12 μs    |
| pdf_ad_safe Beta/Mooncake forward                                |        |        |        |        |   10.4 ± 0.89 μs    |
| ccdf_ad_safe Weibull/Mooncake reverse                            |        |        |        |        |    9.51 ± 1.1 μs    |
| pdf_ad_safe Gamma/ForwardDiff                                    |        |        |        |        |   0.651 ± 0.13 μs   |
| pdf_ad_safe GeneralizedGamma/Enzyme reverse                      |        |        |        |        |   1.21 ± 0.03 μs    |
| cdf_ad_safe LogNormal/ForwardDiff                                |        |        |        |        |   0.481 ± 0.04 μs   |
| nondifferentiable captured value/Mooncake reverse                |        |        |        |        |   3.68 ± 0.55 μs    |
| logpdf Gamma at shape 1/Mooncake reverse                         |        |        |        |        |     21.9 ± 3 μs     |
| logccdf_ad_safe Skellam/ReverseDiff (compiled)                   |        |        |        |        |    27 ± 0.77 μs     |
| logcdf_ad_safe LogNormal/ReverseDiff (tape)                      |        |        |        |        |   9.17 ± 0.62 μs    |
| pdf_ad_safe Weibull/ReverseDiff (tape)                           |        |        |        |        |   13.2 ± 0.69 μs    |
| _skellam_cdf direct (k &lt; 0)/ReverseDiff (tape)                |        |        |        |        |   4.68 ± 0.13 μs    |
| logcdf_ad_safe Beta/ReverseDiff (tape)                           |        |        |        |        |   6.28 ± 0.37 μs    |
| ccdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)             |        |        |        |        |   12.2 ± 0.85 μs    |
| logcdf_ad_safe GeneralizedGamma/Mooncake reverse                 |        |        |        |        |    13.4 ± 1.1 μs    |
| ccdf_ad_safe Skellam/Mooncake reverse                            |        |        |        |        | 0.0687 ± 0.0037 ms  |
| logccdf_ad_safe Beta/Enzyme forward                              |        |        |        |        |   6.99 ± 0.18 μs    |
| logcdf_ad_safe Skellam/ForwardDiff                               |        |        |        |        |   22.7 ± 0.11 μs    |
| pdf_ad_safe LogNormal/Enzyme forward                             |        |        |        |        |   3.78 ± 0.13 μs    |
| ccdf_ad_safe location-scale TDist/Mooncake forward               |        |        |        |        |     20 ± 1.2 μs     |
| _gamma_cdf direct/ReverseDiff (tape)                             |        |        |        |        |   0.711 ± 0.04 μs   |
| cdf_ad_safe Beta/ForwardDiff                                     |        |        |        |        |    3 ± 0.039 μs     |
| cdf_ad_safe Skellam/ReverseDiff (compiled)                       |        |        |        |        |   26.1 ± 0.41 μs    |
| logcdf_ad_safe Gamma/ForwardDiff                                 |        |        |        |        |   1.46 ± 0.14 μs    |
| logcdf_ad_safe Gamma/Mooncake forward                            |        |        |        |        |   8.08 ± 0.76 μs    |
| logcdf GeneralizedGamma/Mooncake forward                         |        |        |        |        |   15.8 ± 0.81 μs    |
| cdf_ad_safe location-scale TDist/Mooncake forward                |        |        |        |        |    20.1 ± 1.3 μs    |
| logpdf Gamma at shape 1/Enzyme reverse                           |        |        |        |        |   0.23 ± 0.001 μs   |
| pdf_ad_safe Weibull/ReverseDiff (compiled)                       |        |        |        |        |   13.4 ± 0.75 μs    |
| logccdf_ad_safe LogNormal/Mooncake forward                       |        |        |        |        |    10.8 ± 0.8 μs    |
| primal_distribution truncated window/Mooncake forward            |        |        |        |        |   11.8 ± 0.69 μs    |
| fixed_draw pinned realisation/Enzyme forward                     |        |        |        |        |   3.64 ± 0.13 μs    |
| logcdf_ad_safe Weibull/Mooncake forward                          |        |        |        |        |    7.7 ± 0.65 μs    |
| logpdf Gamma at shape 1/ForwardDiff                              |        |        |        |        |   0.571 ± 0.12 μs   |
| logccdf_ad_safe Skellam/ForwardDiff                              |        |        |        |        |   22.7 ± 0.14 μs    |
| ccdf_ad_safe GeneralizedGamma/ForwardDiff                        |        |        |        |        |   2.19 ± 0.13 μs    |
| ccdf_ad_safe TDist/Enzyme reverse                                |        |        |        |        |   2.19 ± 0.16 μs    |
| logccdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)          |        |        |        |        |    10.3 ± 0.5 μs    |
| logsumexp_stream geometric/Enzyme forward                        |        |        |        |        |   3.97 ± 0.12 μs    |
| pdf_ad_safe Gamma/ReverseDiff (tape)                             |        |        |        |        |   12.4 ± 0.77 μs    |
| cdf_ad_safe Beta/ReverseDiff (tape)                              |        |        |        |        |   6.05 ± 0.45 μs    |
| ccdf_ad_safe GeneralizedGamma/Enzyme reverse                     |        |        |        |        |   2.13 ± 0.01 μs    |
| pdf_ad_safe LogNormal/Mooncake forward                           |        |        |        |        |   7.53 ± 0.67 μs    |
| logcdf_ad_safe Beta/Mooncake reverse                             |        |        |        |        |    21.9 ± 2.7 μs    |
| pdf_ad_safe Weibull/Enzyme forward                               |        |        |        |        |   3.82 ± 0.12 μs    |
| cdf_ad_safe TDist/Enzyme reverse                                 |        |        |        |        |   2.34 ± 0.18 μs    |
| logcdf_ad_safe Weibull/ReverseDiff (tape)                        |        |        |        |        |   4.44 ± 0.48 μs    |
| cdf_ad_safe Beta/Enzyme forward                                  |        |        |        |        |   6.28 ± 0.12 μs    |
| cdf_ad_safe TDist/Mooncake reverse                               |        |        |        |        |    19.1 ± 3.5 μs    |
| ccdf_ad_safe TDist/ReverseDiff (compiled)                        |        |        |        |        |    13 ± 0.65 μs     |
| logcdf_ad_safe location-scale TDist/ReverseDiff (tape)           |        |        |        |        |   20.9 ± 0.87 μs    |
| ccdf_ad_safe LogNormal/Enzyme reverse                            |        |        |        |        |   0.18 ± 0.001 μs   |
| logccdf_ad_safe TDist/ReverseDiff (compiled)                     |        |        |        |        |   13.2 ± 0.74 μs    |
| logccdf_ad_safe LogNormal/ReverseDiff (compiled)                 |        |        |        |        |   7.69 ± 0.58 μs    |
| logccdf_ad_safe Beta/Mooncake forward                            |        |        |        |        |   12.3 ± 0.76 μs    |
| ccdf_ad_safe Beta/ForwardDiff                                    |        |        |        |        |   3.01 ± 0.03 μs    |
| cdf_ad_safe TDist/Mooncake forward                               |        |        |        |        |    10.8 ± 0.8 μs    |
| logccdf_ad_safe location-scale TDist/ReverseDiff (compiled)      |        |        |        |        |   21.5 ± 0.94 μs    |
| nondifferentiable wrapped term/Mooncake forward                  |        |        |        |        |   3.71 ± 0.41 μs    |
| logccdf_ad_safe Weibull/ReverseDiff (compiled)                   |        |        |        |        |   4.08 ± 0.54 μs    |
| _skellam_cdf direct (k &gt;= 0)/Enzyme forward                   |        |        |        |        |   7.39 ± 0.13 μs    |
| _t_cdf direct/Enzyme forward                                     |        |        |        |        |   4.29 ± 0.12 μs    |
| logcdf_ad_safe Weibull/Mooncake reverse                          |        |        |        |        |    20.8 ± 2.8 μs    |
| primal_distribution truncated window/ReverseDiff (tape)          |        |        |        |        |   3.04 ± 0.38 μs    |
| nondifferentiable array argument/Enzyme forward                  |        |        |        |        |   3.67 ± 0.15 μs    |
| ad_eltype seeds a differentiable buffer/ForwardDiff              |        |        |        |        |   0.451 ± 0.16 μs   |
| cdf_ad_safe Skellam/ReverseDiff (tape)                           |        |        |        |        |   26.1 ± 0.39 μs    |
| logcdf_ad_safe location-scale TDist/Enzyme reverse               |        |        |        |        |    3.2 ± 0.1 μs     |
| _t_cdf direct/Mooncake reverse                                   |        |        |        |        |   6.11 ± 0.56 μs    |
| cdf_ad_safe Weibull/Mooncake reverse                             |        |        |        |        |     9.5 ± 1 μs      |
| logccdf_ad_safe GeneralizedGamma/Enzyme forward                  |        |        |        |        |   5.64 ± 0.09 μs    |
| logpdf Gamma at shape 1/Mooncake forward                         |        |        |        |        |   8.82 ± 0.94 μs    |
| nondifferentiable wrapped term/Enzyme reverse                    |        |        |        |        |     0.04 ± 0 μs     |
| logcdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)           |        |        |        |        |   10.9 ± 0.72 μs    |
| cdf_ad_safe LogNormal/Enzyme forward                             |        |        |        |        |   3.77 ± 0.13 μs    |
| logcdf_ad_safe location-scale TDist/Enzyme forward               |        |        |        |        |   6.65 ± 0.16 μs    |
| logccdf_ad_safe LogNormal/ForwardDiff                            |        |        |        |        |   0.541 ± 0.05 μs   |
| logsumexp_stream geometric/Mooncake forward                      |        |        |        |        |   6.57 ± 0.63 μs    |
| pdf_ad_safe Weibull/ForwardDiff                                  |        |        |        |        |   0.531 ± 0.03 μs   |
| ccdf_ad_safe location-scale TDist/ReverseDiff (tape)             |        |        |        |        |   21.8 ± 0.96 μs    |
| cdf_ad_safe location-scale TDist/Mooncake reverse                |        |        |        |        |    18.9 ± 1.6 μs    |
| cdf_ad_safe TDist/Enzyme forward                                 |        |        |        |        |   5.38 ± 0.11 μs    |
| logccdf_ad_safe Gamma/ForwardDiff                                |        |        |        |        |   1.49 ± 0.021 μs   |
| logcdf_ad_safe TDist/Enzyme forward                              |        |        |        |        |   5.88 ± 0.11 μs    |
| ccdf_ad_safe GeneralizedGamma/Mooncake forward                   |        |        |        |        |     15.9 ± 1 μs     |
| logcdf_ad_safe Beta/ReverseDiff (compiled)                       |        |        |        |        |    6.3 ± 0.39 μs    |
| logcdf_ad_safe GeneralizedGamma/ForwardDiff                      |        |        |        |        |   2.19 ± 0.12 μs    |
| _gamma_cdf direct/ReverseDiff (compiled)                         |        |        |        |        |   0.701 ± 0.03 μs   |
| logcdf_ad_safe Weibull/Enzyme reverse                            |        |        |        |        |   0.24 ± 0.001 μs   |
| _gamma_cdf direct/ForwardDiff                                    |        |        |        |        |   0.561 ± 0.02 μs   |
| _skellam_cdf direct (k &lt; 0)/Enzyme forward                    |        |        |        |        |   7.89 ± 0.15 μs    |
| logccdf_ad_safe LogNormal/Enzyme reverse                         |        |        |        |        |   0.24 ± 0.001 μs   |
| ccdf_ad_safe Gamma/ReverseDiff (tape)                            |        |        |        |        |   5.03 ± 0.38 μs    |
| nondifferentiable captured value/ReverseDiff (compiled)          |        |        |        |        |   0.881 ± 0.16 μs   |
| logcdf_ad_safe GeneralizedGamma/ReverseDiff (tape)               |        |        |        |        |    11 ± 0.74 μs     |
| ccdf_ad_safe Gamma/Mooncake reverse                              |        |        |        |        |    17.7 ± 2.2 μs    |
| _skellam_cdf direct (k &gt;= 0)/ReverseDiff (compiled)           |        |        |        |        |    4.17 ± 0.1 μs    |
| logccdf_ad_safe GeneralizedGamma/Mooncake forward                |        |        |        |        |   16.1 ± 0.65 μs    |
| ccdf_ad_safe Weibull/Mooncake forward                            |        |        |        |        |    8.72 ± 0.9 μs    |
| pdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                  |        |        |        |        |   22.3 ± 0.79 μs    |
| logccdf_ad_safe TDist/Mooncake reverse                           |        |        |        |        |    20.9 ± 3.5 μs    |
| logccdf_ad_safe GeneralizedGamma/Enzyme reverse                  |        |        |        |        |   2.24 ± 0.011 μs   |
| logccdf_ad_safe TDist/Mooncake forward                           |        |        |        |        |   12.1 ± 0.96 μs    |
| ccdf_ad_safe LogNormal/Mooncake reverse                          |        |        |        |        |    17.8 ± 2.4 μs    |
| ccdf_ad_safe TDist/Mooncake reverse                              |        |        |        |        |    18.5 ± 3.6 μs    |
| _beta_cdf direct/ReverseDiff (compiled)                          |        |        |        |        |  0.881 ± 0.049 μs   |
| logcdf_ad_safe Skellam/Enzyme reverse                            |        |        |        |        |  0.041 ± 7e-05 ms   |
| nondifferentiable wrapped term/Enzyme forward                    |        |        |        |        |   3.63 ± 0.12 μs    |
| logcdf_ad_safe Skellam/Mooncake forward                          |        |        |        |        | 0.0913 ± 0.0011 ms  |
| pdf_ad_safe Weibull/Mooncake forward                             |        |        |        |        |   8.47 ± 0.72 μs    |
| primal_distribution truncated window/Enzyme reverse              |        |        |        |        |   0.201 ± 0.01 μs   |
| cdf_ad_safe Weibull/Mooncake forward                             |        |        |        |        |   8.69 ± 0.91 μs    |
| nondifferentiable captured value/Enzyme forward                  |        |        |        |        |   3.65 ± 0.13 μs    |
| cdf_ad_safe location-scale TDist/ReverseDiff (tape)              |        |        |        |        |   20.9 ± 0.91 μs    |
| cdf_ad_safe GeneralizedGamma/ForwardDiff                         |        |        |        |        |   2.16 ± 0.081 μs   |
| ad_eltype seeds a differentiable buffer/ReverseDiff (tape)       |        |        |        |        |   4.04 ± 0.52 μs    |
| ccdf_ad_safe LogNormal/Enzyme forward                            |        |        |        |        |   3.75 ± 0.14 μs    |
| logccdf_ad_safe TDist/ForwardDiff                                |        |        |        |        |   2.34 ± 0.011 μs   |
| logcdf GeneralizedGamma/Mooncake reverse                         |        |        |        |        |     13.4 ± 1 μs     |
| logcdf_ad_safe Skellam/Enzyme forward                            |        |        |        |        | 0.0453 ± 0.00024 ms |
| logsumexp_stream geometric/Enzyme reverse                        |        |        |        |        |   1.49 ± 0.02 μs    |
| fixed_draw pinned realisation/ReverseDiff (compiled)             |        |        |        |        |  0.641 ± 0.051 μs   |
| ccdf_ad_safe TDist/Mooncake forward                              |        |        |        |        |    10.5 ± 0.6 μs    |
| cdf_ad_safe location-scale TDist/Enzyme reverse                  |        |        |        |        |   2.47 ± 0.05 μs    |
| logccdf_ad_safe Gamma/Enzyme reverse                             |        |        |        |        |   1.13 ± 0.011 μs   |
| cdf_ad_safe Skellam/Enzyme reverse                               |        |        |        |        |   22.3 ± 0.059 μs   |
| ad_eltype seeds a differentiable buffer/Mooncake reverse         |        |        |        |        |   4.74 ± 0.73 μs    |
| _beta_cdf direct/Enzyme reverse                                  |        |        |        |        |  0.421 ± 0.001 μs   |
| nondifferentiable captured value/Enzyme reverse                  |        |        |        |        |     0.04 ± 0 μs     |
| ccdf_ad_safe Skellam/ForwardDiff                                 |        |        |        |        |   22.6 ± 0.14 μs    |
| logcdf_ad_safe LogNormal/ForwardDiff                             |        |        |        |        |   0.531 ± 0.12 μs   |
| ccdf_ad_safe LogNormal/ReverseDiff (tape)                        |        |        |        |        |   6.71 ± 0.57 μs    |
| cdf_ad_safe Beta/Mooncake forward                                |        |        |        |        |    11.7 ± 0.6 μs    |
| ad_eltype seeds a differentiable buffer/ReverseDiff (compiled)   |        |        |        |        |   4.04 ± 0.52 μs    |
| ccdf_ad_safe location-scale TDist/ForwardDiff                    |        |        |        |        |   2.75 ± 0.13 μs    |
| logcdf_ad_safe Beta/Enzyme reverse                               |        |        |        |        |   3.29 ± 0.02 μs    |
| _beta_cdf direct/Mooncake reverse                                |        |        |        |        |   4.52 ± 0.52 μs    |
| cdf_ad_safe TDist/ReverseDiff (compiled)                         |        |        |        |        |   13.2 ± 0.75 μs    |
| nondifferentiable array argument/ReverseDiff (tape)              |        |        |        |        |   0.651 ± 0.17 μs   |
| logccdf_ad_safe LogNormal/ReverseDiff (tape)                     |        |        |        |        |   7.77 ± 0.57 μs    |
| pdf_ad_safe Gamma/Enzyme forward                                 |        |        |        |        |   3.95 ± 0.13 μs    |
| primal_distribution left-truncated window/ForwardDiff            |        |        |        |        |   0.521 ± 0.01 μs   |
| logccdf_ad_safe LogNormal/Mooncake reverse                       |        |        |        |        |    12.2 ± 1.1 μs    |
| cdf_ad_safe Beta/Mooncake reverse                                |        |        |        |        |     21.6 ± 3 μs     |
| primal_distribution left-truncated window/Enzyme reverse         |        |        |        |        |   0.26 ± 0.001 μs   |
| cdf_ad_safe Weibull/Enzyme forward                               |        |        |        |        |    3.8 ± 0.14 μs    |
| cdf_ad_safe Weibull/ForwardDiff                                  |        |        |        |        |   0.481 ± 0.13 μs   |
| primal_distribution left-truncated window/Mooncake forward       |        |        |        |        |   9.05 ± 0.48 μs    |
| logccdf_ad_safe Skellam/Mooncake forward                         |        |        |        |        | 0.0916 ± 0.0013 ms  |
| _gamma_cdf direct/Mooncake forward                               |        |        |        |        |   4.92 ± 0.48 μs    |
| logcdf_ad_safe Weibull/ReverseDiff (compiled)                    |        |        |        |        |   4.29 ± 0.47 μs    |
| cdf_ad_safe Gamma/Enzyme forward                                 |        |        |        |        |   4.71 ± 0.15 μs    |
| ccdf_ad_safe Weibull/Enzyme forward                              |        |        |        |        |   3.81 ± 0.14 μs    |
| logccdf_ad_safe Beta/Mooncake reverse                            |        |        |        |        |    22.1 ± 2.9 μs    |
| _skellam_cdf direct (k &gt;= 0)/Enzyme reverse                   |        |        |        |        |   3.65 ± 0.02 μs    |
| logcdf_ad_safe LogNormal/Enzyme forward                          |        |        |        |        |   3.81 ± 0.15 μs    |
| fixed_draw pinned realisation/Mooncake reverse                   |        |        |        |        |    3.74 ± 0.6 μs    |
| _t_cdf direct/ReverseDiff (compiled)                             |        |        |        |        |   2.74 ± 0.36 μs    |
| logccdf_ad_safe TDist/ReverseDiff (tape)                         |        |        |        |        |   13.1 ± 0.73 μs    |
| pdf_ad_safe LogNormal/ForwardDiff                                |        |        |        |        |   0.45 ± 0.019 μs   |
| logpdf Gamma at shape 1/ReverseDiff (tape)                       |        |        |        |        |   11.8 ± 0.73 μs    |
| primal_distribution truncated window/ForwardDiff                 |        |        |        |        |   0.521 ± 0.01 μs   |
| primal_distribution truncated window/ReverseDiff (compiled)      |        |        |        |        |   3.04 ± 0.43 μs    |
| pdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)              |        |        |        |        |   22.3 ± 0.83 μs    |
| ccdf_ad_safe TDist/ForwardDiff                                   |        |        |        |        |   2.28 ± 0.011 μs   |
| cdf_ad_safe Gamma/ReverseDiff (compiled)                         |        |        |        |        |   3.89 ± 0.62 μs    |
| _skellam_cdf direct (k &gt;= 0)/ForwardDiff                      |        |        |        |        |   3.97 ± 0.03 μs    |
| logcdf_ad_safe Gamma/Enzyme reverse                              |        |        |        |        |   1.33 ± 0.01 μs    |
| ccdf_ad_safe location-scale TDist/Enzyme reverse                 |        |        |        |        |   2.47 ± 0.069 μs   |
| ccdf_ad_safe Weibull/ReverseDiff (compiled)                      |        |        |        |        |   4.65 ± 0.54 μs    |
| cdf_ad_safe GeneralizedGamma/Enzyme forward                      |        |        |        |        |   5.58 ± 0.15 μs    |
| logcdf_ad_safe GeneralizedGamma/Enzyme reverse                   |        |        |        |        |   2.85 ± 0.039 μs   |
| ccdf_ad_safe Skellam/ReverseDiff (compiled)                      |        |        |        |        |     27 ± 0.9 μs     |
| nondifferentiable captured value/ReverseDiff (tape)              |        |        |        |        |   0.881 ± 0.17 μs   |
| ccdf_ad_safe TDist/Enzyme forward                                |        |        |        |        |    5.4 ± 0.11 μs    |
| ccdf_ad_safe location-scale TDist/Enzyme forward                 |        |        |        |        |   5.99 ± 0.13 μs    |
| nondifferentiable array argument/ForwardDiff                     |        |        |        |        |   0.32 ± 0.11 μs    |
| logcdf_ad_safe TDist/ForwardDiff                                 |        |        |        |        |   2.34 ± 0.019 μs   |
| cdf_ad_safe location-scale TDist/Enzyme forward                  |        |        |        |        |   5.99 ± 0.17 μs    |
| logcdf_ad_safe location-scale TDist/Mooncake reverse             |        |        |        |        |    18.8 ± 1.2 μs    |
| logpdf Gamma at shape 1/ReverseDiff (compiled)                   |        |        |        |        |   11.8 ± 0.74 μs    |
| _skellam_cdf direct (k &lt; 0)/ForwardDiff                       |        |        |        |        |   4.42 ± 0.05 μs    |
| ccdf_ad_safe Beta/ReverseDiff (tape)                             |        |        |        |        |    7.54 ± 0.5 μs    |
| logcdf_ad_safe Beta/ForwardDiff                                  |        |        |        |        |   3.06 ± 0.029 μs   |
| ccdf_ad_safe Weibull/ForwardDiff                                 |        |        |        |        |   0.451 ± 0.12 μs   |
| pdf_ad_safe LogNormal/Enzyme reverse                             |        |        |        |        |   0.18 ± 0.001 μs   |
| cdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                  |        |        |        |        |   10.3 ± 0.75 μs    |
| cdf_ad_safe LogNormal/Enzyme reverse                             |        |        |        |        |   0.18 ± 0.001 μs   |
| logccdf_ad_safe Weibull/ForwardDiff                              |        |        |        |        |   0.411 ± 0.13 μs   |
| logccdf_ad_safe location-scale TDist/Enzyme reverse              |        |        |        |        |    3.18 ± 0.1 μs    |
| logccdf_ad_safe Beta/ForwardDiff                                 |        |        |        |        |    3.1 ± 0.14 μs    |

### Memory

| Benchmark                                                        | v0.2.3 | v0.2.2 | v0.2.1 | v0.2.0 |     c09070014c23d2...     |
|:---------------------------------------------------------------- |:------:|:------:|:------:|:------:|:-------------------------:|
| logcdf_ad_safe Skellam/Mooncake reverse                          |        |        |        |        | 0.287 k allocs: 0.0332 MB |
| ccdf_ad_safe Skellam/ReverseDiff (tape)                          |        |        |        |        |  0.089 k allocs: 3.86 kB  |
| logccdf_ad_safe location-scale TDist/Mooncake forward            |        |        |        |        |  0.118 k allocs: 6.09 kB  |
| nondifferentiable captured value/ForwardDiff                     |        |        |        |        |    7  allocs: 0.266 kB    |
| primal_distribution left-truncated window/ReverseDiff (compiled) |        |        |        |        |  0.073 k allocs: 2.88 kB  |
| _t_cdf direct/ForwardDiff                                        |        |        |        |        |    7  allocs: 0.266 kB    |
| logccdf_ad_safe GeneralizedGamma/Mooncake reverse                |        |        |        |        |  0.206 k allocs: 9.95 kB  |
| ccdf_ad_safe Beta/Mooncake forward                               |        |        |        |        |  0.082 k allocs: 5.23 kB  |
| _gamma_cdf direct/Enzyme forward                                 |        |        |        |        |    22  allocs: 0.75 kB    |
| cdf_ad_safe location-scale TDist/ForwardDiff                     |        |        |        |        |    7  allocs: 0.359 kB    |
| pdf_ad_safe GeneralizedGamma/ForwardDiff                         |        |        |        |        |    7  allocs: 0.359 kB    |
| logcdf_ad_safe LogNormal/Mooncake reverse                        |        |        |        |        |  0.217 k allocs: 10.3 kB  |
| pdf_ad_safe LogNormal/Mooncake reverse                           |        |        |        |        |  0.244 k allocs: 24.7 kB  |
| pdf_ad_safe Beta/ReverseDiff (tape)                              |        |        |        |        |  0.297 k allocs: 12.3 kB  |
| logcdf_ad_safe Skellam/ReverseDiff (compiled)                    |        |        |        |        |  0.119 k allocs: 4.73 kB  |
| logcdf_ad_safe Gamma/ReverseDiff (tape)                          |        |        |        |        |  0.093 k allocs: 3.75 kB  |
| ad_eltype seeds a differentiable buffer/Enzyme reverse           |        |        |        |        |    4  allocs: 0.203 kB    |
| ad_eltype seeds a differentiable buffer/Mooncake forward         |        |        |        |        |  0.073 k allocs: 3.7 kB   |
| ccdf_ad_safe Gamma/Enzyme forward                                |        |        |        |        |   20  allocs: 0.641 kB    |
| logccdf_ad_safe Weibull/ReverseDiff (tape)                       |        |        |        |        |  0.117 k allocs: 4.56 kB  |
| ccdf_ad_safe Beta/ReverseDiff (compiled)                         |        |        |        |        |  0.115 k allocs: 4.7 kB   |
| pdf_ad_safe GeneralizedGamma/Enzyme forward                      |        |        |        |        |    22  allocs: 0.75 kB    |
| logsumexp_stream geometric/ForwardDiff                           |        |        |        |        |    7  allocs: 0.203 kB    |
| _t_cdf direct/ReverseDiff (tape)                                 |        |        |        |        |  0.045 k allocs: 1.77 kB  |
| _skellam_cdf direct (k &gt;= 0)/Mooncake reverse                 |        |        |        |        |  0.058 k allocs: 2.65 kB  |
| pdf_ad_safe Beta/ForwardDiff                                     |        |        |        |        |    7  allocs: 0.266 kB    |
| logccdf_ad_safe Weibull/Mooncake forward                         |        |        |        |        |  0.074 k allocs: 4.03 kB  |
| nondifferentiable array argument/Mooncake reverse                |        |        |        |        |  0.057 k allocs: 2.51 kB  |
| ccdf_ad_safe Gamma/Mooncake forward                              |        |        |        |        |  0.074 k allocs: 4.03 kB  |
| cdf_ad_safe Weibull/Enzyme reverse                               |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Gamma/Enzyme reverse                                 |        |        |        |        |   2  allocs: 0.0781 kB    |
| logcdf_ad_safe LogNormal/ReverseDiff (compiled)                  |        |        |        |        |  0.205 k allocs: 8.62 kB  |
| nondifferentiable wrapped term/ReverseDiff (tape)                |        |        |        |        |   22  allocs: 0.812 kB    |
| logcdf_ad_safe location-scale TDist/ReverseDiff (compiled)       |        |        |        |        |  0.371 k allocs: 15.1 kB  |
| logccdf_ad_safe Skellam/Mooncake reverse                         |        |        |        |        | 0.287 k allocs: 0.0332 MB |
| logcdf_ad_safe TDist/Mooncake forward                            |        |        |        |        |  0.086 k allocs: 4.53 kB  |
| cdf_ad_safe Gamma/ReverseDiff (tape)                             |        |        |        |        |  0.071 k allocs: 2.78 kB  |
| logcdf_ad_safe GeneralizedGamma/Mooncake forward                 |        |        |        |        |  0.094 k allocs: 4.73 kB  |
| cdf_ad_safe location-scale TDist/ReverseDiff (compiled)          |        |        |        |        |  0.353 k allocs: 14.6 kB  |
| ccdf_ad_safe GeneralizedGamma/Enzyme forward                     |        |        |        |        |    22  allocs: 0.75 kB    |
| logcdf GeneralizedGamma/ReverseDiff (compiled)                   |        |        |        |        |  0.204 k allocs: 9.03 kB  |
| pdf_ad_safe Gamma/Mooncake reverse                               |        |        |        |        | 0.267 k allocs: 0.0315 MB |
| logccdf_ad_safe Beta/ReverseDiff (tape)                          |        |        |        |        |  0.134 k allocs: 5.12 kB  |
| logcdf_ad_safe GeneralizedGamma/Enzyme forward                   |        |        |        |        |    22  allocs: 0.75 kB    |
| cdf_ad_safe LogNormal/ReverseDiff (tape)                         |        |        |        |        |  0.16 k allocs: 5.98 kB   |
| ccdf_ad_safe Weibull/Enzyme reverse                              |        |        |        |        |   2  allocs: 0.0781 kB    |
| logcdf GeneralizedGamma/ReverseDiff (tape)                       |        |        |        |        |  0.204 k allocs: 9.03 kB  |
| ccdf_ad_safe Skellam/Enzyme reverse                              |        |        |        |        |   2  allocs: 0.0781 kB    |
| ccdf_ad_safe GeneralizedGamma/Mooncake reverse                   |        |        |        |        |  0.196 k allocs: 9.6 kB   |
| pdf_ad_safe Gamma/ReverseDiff (compiled)                         |        |        |        |        |  0.298 k allocs: 12.1 kB  |
| logcdf_ad_safe TDist/Enzyme reverse                              |        |        |        |        |    8  allocs: 0.594 kB    |
| logccdf_ad_safe Skellam/Enzyme forward                           |        |        |        |        |   20  allocs: 0.641 kB    |
| logccdf_ad_safe Gamma/Mooncake forward                           |        |        |        |        |  0.074 k allocs: 4.03 kB  |
| _skellam_cdf direct (k &lt; 0)/Mooncake reverse                  |        |        |        |        |  0.058 k allocs: 2.65 kB  |
| logcdf_ad_safe Weibull/ForwardDiff                               |        |        |        |        |    7  allocs: 0.266 kB    |
| nondifferentiable array argument/Mooncake forward                |        |        |        |        |  0.066 k allocs: 3.27 kB  |
| ad_eltype seeds a differentiable buffer/Enzyme forward           |        |        |        |        |   23  allocs: 0.828 kB    |
| logcdf_ad_safe Gamma/ReverseDiff (compiled)                      |        |        |        |        |  0.093 k allocs: 3.75 kB  |
| pdf_ad_safe Beta/ReverseDiff (compiled)                          |        |        |        |        |  0.297 k allocs: 12.3 kB  |
| _skellam_cdf direct (k &lt; 0)/Enzyme reverse                    |        |        |        |        |   2  allocs: 0.0781 kB    |
| ccdf_ad_safe Gamma/ReverseDiff (compiled)                        |        |        |        |        |  0.097 k allocs: 4.02 kB  |
| ccdf_ad_safe TDist/ReverseDiff (tape)                            |        |        |        |        |  0.206 k allocs: 8.94 kB  |
| fixed_draw pinned realisation/Enzyme reverse                     |        |        |        |        |   2  allocs: 0.0781 kB    |
| logsumexp_stream geometric/Mooncake reverse                      |        |        |        |        |  0.111 k allocs: 17.2 kB  |
| logccdf_ad_safe Weibull/Mooncake reverse                         |        |        |        |        |  0.213 k allocs: 25.9 kB  |
| _skellam_cdf direct (k &lt; 0)/ReverseDiff (compiled)            |        |        |        |        |   17  allocs: 0.672 kB    |
| cdf_ad_safe Beta/ReverseDiff (compiled)                          |        |        |        |        |  0.085 k allocs: 3.58 kB  |
| cdf_ad_safe Gamma/ForwardDiff                                    |        |        |        |        |    7  allocs: 0.266 kB    |
| _beta_cdf direct/Mooncake forward                                |        |        |        |        |  0.064 k allocs: 3.12 kB  |
| logcdf_ad_safe location-scale TDist/ForwardDiff                  |        |        |        |        |    7  allocs: 0.359 kB    |
| logccdf_ad_safe Weibull/Enzyme reverse                           |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe TDist/Enzyme reverse                             |        |        |        |        |    8  allocs: 0.594 kB    |
| logccdf_ad_safe location-scale TDist/ForwardDiff                 |        |        |        |        |    7  allocs: 0.359 kB    |
| primal_distribution truncated window/Enzyme forward              |        |        |        |        |   20  allocs: 0.641 kB    |
| logsumexp_stream geometric/ReverseDiff (compiled)                |        |        |        |        |  1.36 k allocs: 0.053 MB  |
| logcdf_ad_safe LogNormal/Enzyme reverse                          |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe Gamma/Enzyme forward                             |        |        |        |        |   20  allocs: 0.641 kB    |
| pdf_ad_safe Weibull/Mooncake reverse                             |        |        |        |        | 0.265 k allocs: 0.0317 MB |
| ccdf_ad_safe Beta/Enzyme forward                                 |        |        |        |        |   20  allocs: 0.641 kB    |
| _gamma_cdf direct/Mooncake reverse                               |        |        |        |        |  0.063 k allocs: 2.88 kB  |
| cdf_ad_safe GeneralizedGamma/Mooncake forward                    |        |        |        |        |  0.094 k allocs: 4.73 kB  |
| logccdf_ad_safe Gamma/ReverseDiff (tape)                         |        |        |        |        |  0.072 k allocs: 2.83 kB  |
| logccdf_ad_safe GeneralizedGamma/ForwardDiff                     |        |        |        |        |    7  allocs: 0.359 kB    |
| _skellam_cdf direct (k &gt;= 0)/Mooncake forward                 |        |        |        |        |  0.058 k allocs: 2.97 kB  |
| pdf_ad_safe GeneralizedGamma/Mooncake forward                    |        |        |        |        |  0.106 k allocs: 5.3 kB   |
| nondifferentiable wrapped term/ReverseDiff (compiled)            |        |        |        |        |   22  allocs: 0.812 kB    |
| cdf_ad_safe Beta/Enzyme reverse                                  |        |        |        |        |   2  allocs: 0.0781 kB    |
| pdf_ad_safe LogNormal/ReverseDiff (tape)                         |        |        |        |        |  0.221 k allocs: 9.19 kB  |
| cdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)              |        |        |        |        |  0.183 k allocs: 7.27 kB  |
| cdf_ad_safe Skellam/Mooncake reverse                             |        |        |        |        | 0.275 k allocs: 0.0326 MB |
| ccdf_ad_safe Skellam/Enzyme forward                              |        |        |        |        |   20  allocs: 0.641 kB    |
| pdf_ad_safe LogNormal/ReverseDiff (compiled)                     |        |        |        |        |  0.221 k allocs: 9.19 kB  |
| ccdf_ad_safe LogNormal/Mooncake forward                          |        |        |        |        |  0.08 k allocs: 4.25 kB   |
| ccdf_ad_safe Weibull/ReverseDiff (tape)                          |        |        |        |        |  0.137 k allocs: 5.19 kB  |
| nondifferentiable wrapped term/ForwardDiff                       |        |        |        |        |    7  allocs: 0.266 kB    |
| cdf_ad_safe Skellam/Enzyme forward                               |        |        |        |        |   20  allocs: 0.641 kB    |
| pdf_ad_safe Beta/Enzyme reverse                                  |        |        |        |        |    20  allocs: 1.27 kB    |
| pdf_ad_safe GeneralizedGamma/Mooncake reverse                    |        |        |        |        |  0.229 k allocs: 11.5 kB  |
| cdf_ad_safe LogNormal/Mooncake reverse                           |        |        |        |        |  0.234 k allocs: 24.2 kB  |
| _t_cdf direct/Mooncake forward                                   |        |        |        |        |  0.063 k allocs: 3.16 kB  |
| logccdf_ad_safe LogNormal/Enzyme forward                         |        |        |        |        |   20  allocs: 0.641 kB    |
| ccdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                 |        |        |        |        |  0.209 k allocs: 9.34 kB  |
| cdf_ad_safe TDist/ForwardDiff                                    |        |        |        |        |    7  allocs: 0.203 kB    |
| logccdf_ad_safe Gamma/ReverseDiff (compiled)                     |        |        |        |        |  0.072 k allocs: 2.83 kB  |
| logpdf Gamma at shape 1/Enzyme forward                           |        |        |        |        |   20  allocs: 0.641 kB    |
| logcdf_ad_safe Weibull/Enzyme forward                            |        |        |        |        |   20  allocs: 0.641 kB    |
| logccdf_ad_safe location-scale TDist/Enzyme forward              |        |        |        |        |    22  allocs: 0.75 kB    |
| logccdf_ad_safe Skellam/ReverseDiff (tape)                       |        |        |        |        |  0.111 k allocs: 4.48 kB  |
| logcdf_ad_safe TDist/ReverseDiff (compiled)                      |        |        |        |        |  0.224 k allocs: 9.44 kB  |
| fixed_draw pinned realisation/Mooncake forward                   |        |        |        |        |  0.058 k allocs: 2.95 kB  |
| logccdf_ad_safe location-scale TDist/ReverseDiff (tape)          |        |        |        |        |  0.395 k allocs: 15.8 kB  |
| ccdf_ad_safe Gamma/Enzyme reverse                                |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe Skellam/Enzyme reverse                           |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Gamma/Mooncake reverse                               |        |        |        |        |  0.213 k allocs: 25.9 kB  |
| logcdf_ad_safe Gamma/Mooncake reverse                            |        |        |        |        |  0.214 k allocs: 26.1 kB  |
| cdf_ad_safe GeneralizedGamma/Mooncake reverse                    |        |        |        |        |  0.196 k allocs: 9.6 kB   |
| logcdf_ad_safe location-scale TDist/Mooncake forward             |        |        |        |        |  0.118 k allocs: 6.09 kB  |
| logcdf_ad_safe TDist/Mooncake reverse                            |        |        |        |        |  0.234 k allocs: 19.8 kB  |
| ccdf_ad_safe location-scale TDist/ReverseDiff (compiled)         |        |        |        |        |  0.378 k allocs: 15.4 kB  |
| cdf_ad_safe Skellam/ForwardDiff                                  |        |        |        |        |    7  allocs: 0.266 kB    |
| ccdf_ad_safe LogNormal/ReverseDiff (compiled)                    |        |        |        |        |  0.144 k allocs: 5.48 kB  |
| logcdf_ad_safe TDist/ReverseDiff (tape)                          |        |        |        |        |  0.224 k allocs: 9.44 kB  |
| nondifferentiable captured value/Mooncake forward                |        |        |        |        |  0.058 k allocs: 2.95 kB  |
| cdf_ad_safe Skellam/Mooncake forward                             |        |        |        |        |   0.093 k allocs: 5 kB    |
| pdf_ad_safe Gamma/Enzyme reverse                                 |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Weibull/ReverseDiff (compiled)                       |        |        |        |        |  0.157 k allocs: 5.81 kB  |
| cdf_ad_safe Weibull/ReverseDiff (tape)                           |        |        |        |        |  0.157 k allocs: 5.81 kB  |
| logcdf GeneralizedGamma/ForwardDiff                              |        |        |        |        |    7  allocs: 0.359 kB    |
| logsumexp_stream geometric/ReverseDiff (tape)                    |        |        |        |        |  1.36 k allocs: 0.053 MB  |
| nondifferentiable array argument/Enzyme reverse                  |        |        |        |        |    4  allocs: 0.156 kB    |
| pdf_ad_safe Beta/Enzyme forward                                  |        |        |        |        |   20  allocs: 0.641 kB    |
| primal_distribution truncated window/Mooncake reverse            |        |        |        |        |  0.217 k allocs: 10.3 kB  |
| cdf_ad_safe LogNormal/Mooncake forward                           |        |        |        |        |  0.08 k allocs: 4.25 kB   |
| ccdf_ad_safe LogNormal/ForwardDiff                               |        |        |        |        |    7  allocs: 0.266 kB    |
| logcdf_ad_safe Beta/Enzyme forward                               |        |        |        |        |   22  allocs: 0.938 kB    |
| _beta_cdf direct/ReverseDiff (tape)                              |        |        |        |        |   18  allocs: 0.719 kB    |
| _t_cdf direct/Enzyme reverse                                     |        |        |        |        |   2  allocs: 0.0781 kB    |
| _skellam_cdf direct (k &lt; 0)/Mooncake forward                  |        |        |        |        |  0.058 k allocs: 2.97 kB  |
| ccdf_ad_safe Gamma/ForwardDiff                                   |        |        |        |        |    7  allocs: 0.266 kB    |
| pdf_ad_safe Beta/Mooncake reverse                                |        |        |        |        | 0.263 k allocs: 0.0326 MB |
| logccdf_ad_safe location-scale TDist/Mooncake reverse            |        |        |        |        |  0.278 k allocs: 14.2 kB  |
| primal_distribution left-truncated window/Enzyme forward         |        |        |        |        |   20  allocs: 0.641 kB    |
| _beta_cdf direct/Enzyme forward                                  |        |        |        |        |    22  allocs: 0.75 kB    |
| fixed_draw pinned realisation/ReverseDiff (tape)                 |        |        |        |        |   22  allocs: 0.812 kB    |
| logccdf_ad_safe Beta/Enzyme reverse                              |        |        |        |        |    4  allocs: 0.375 kB    |
| logcdf GeneralizedGamma/Enzyme reverse                           |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe Gamma/Mooncake reverse                           |        |        |        |        |   0.214 k allocs: 26 kB   |
| cdf_ad_safe TDist/ReverseDiff (tape)                             |        |        |        |        |  0.206 k allocs: 8.94 kB  |
| logccdf_ad_safe Beta/ReverseDiff (compiled)                      |        |        |        |        |  0.134 k allocs: 5.12 kB  |
| logccdf_ad_safe Weibull/Enzyme forward                           |        |        |        |        |   20  allocs: 0.641 kB    |
| logcdf_ad_safe Gamma/Enzyme forward                              |        |        |        |        |   20  allocs: 0.641 kB    |
| ccdf_ad_safe Skellam/Mooncake forward                            |        |        |        |        |   0.093 k allocs: 5 kB    |
| ccdf_ad_safe location-scale TDist/Mooncake reverse               |        |        |        |        |  0.275 k allocs: 13.7 kB  |
| logccdf_ad_safe TDist/Enzyme forward                             |        |        |        |        |   16  allocs: 0.438 kB    |
| primal_distribution left-truncated window/ReverseDiff (tape)     |        |        |        |        |  0.073 k allocs: 2.88 kB  |
| _skellam_cdf direct (k &gt;= 0)/ReverseDiff (tape)               |        |        |        |        |   17  allocs: 0.672 kB    |
| primal_distribution left-truncated window/Mooncake reverse       |        |        |        |        |  0.187 k allocs: 8.56 kB  |
| cdf_ad_safe LogNormal/ReverseDiff (compiled)                     |        |        |        |        |  0.16 k allocs: 5.98 kB   |
| logccdf_ad_safe GeneralizedGamma/ReverseDiff (tape)              |        |        |        |        |  0.183 k allocs: 7.27 kB  |
| logcdf GeneralizedGamma/Enzyme forward                           |        |        |        |        |    22  allocs: 0.75 kB    |
| pdf_ad_safe Weibull/Enzyme reverse                               |        |        |        |        |   2  allocs: 0.0781 kB    |
| pdf_ad_safe Gamma/Mooncake forward                               |        |        |        |        |  0.087 k allocs: 4.7 kB   |
| ccdf_ad_safe Beta/Mooncake reverse                               |        |        |        |        |  0.217 k allocs: 26.9 kB  |
| nondifferentiable wrapped term/Mooncake reverse                  |        |        |        |        |  0.058 k allocs: 2.57 kB  |
| ccdf_ad_safe Beta/Enzyme reverse                                 |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe GeneralizedGamma/Enzyme reverse                      |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Gamma/Mooncake forward                               |        |        |        |        |  0.074 k allocs: 4.03 kB  |
| _gamma_cdf direct/Enzyme reverse                                 |        |        |        |        |   2  allocs: 0.0781 kB    |
| logcdf_ad_safe Skellam/ReverseDiff (tape)                        |        |        |        |        |  0.119 k allocs: 4.73 kB  |
| nondifferentiable array argument/ReverseDiff (compiled)          |        |        |        |        |   24  allocs: 0.891 kB    |
| logcdf_ad_safe Beta/Mooncake forward                             |        |        |        |        |  0.082 k allocs: 5.23 kB  |
| logcdf_ad_safe LogNormal/Mooncake forward                        |        |        |        |        |  0.094 k allocs: 4.8 kB   |
| _beta_cdf direct/ForwardDiff                                     |        |        |        |        |    7  allocs: 0.359 kB    |
| fixed_draw pinned realisation/ForwardDiff                        |        |        |        |        |    7  allocs: 0.266 kB    |
| pdf_ad_safe Beta/Mooncake forward                                |        |        |        |        |  0.087 k allocs: 4.72 kB  |
| ccdf_ad_safe Weibull/Mooncake reverse                            |        |        |        |        |  0.169 k allocs: 8.1 kB   |
| pdf_ad_safe Gamma/ForwardDiff                                    |        |        |        |        |    7  allocs: 0.266 kB    |
| pdf_ad_safe GeneralizedGamma/Enzyme reverse                      |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe LogNormal/ForwardDiff                                |        |        |        |        |    7  allocs: 0.266 kB    |
| nondifferentiable captured value/Mooncake reverse                |        |        |        |        |  0.053 k allocs: 2.35 kB  |
| logpdf Gamma at shape 1/Mooncake reverse                         |        |        |        |        | 0.267 k allocs: 0.0314 MB |
| logccdf_ad_safe Skellam/ReverseDiff (compiled)                   |        |        |        |        |  0.111 k allocs: 4.48 kB  |
| logcdf_ad_safe LogNormal/ReverseDiff (tape)                      |        |        |        |        |  0.205 k allocs: 8.62 kB  |
| pdf_ad_safe Weibull/ReverseDiff (tape)                           |        |        |        |        |  0.265 k allocs: 11.1 kB  |
| _skellam_cdf direct (k &lt; 0)/ReverseDiff (tape)                |        |        |        |        |   17  allocs: 0.672 kB    |
| logcdf_ad_safe Beta/ReverseDiff (tape)                           |        |        |        |        |  0.11 k allocs: 4.38 kB   |
| ccdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)             |        |        |        |        |  0.209 k allocs: 9.34 kB  |
| logcdf_ad_safe GeneralizedGamma/Mooncake reverse                 |        |        |        |        |  0.196 k allocs: 9.65 kB  |
| ccdf_ad_safe Skellam/Mooncake reverse                            |        |        |        |        | 0.281 k allocs: 0.0328 MB |
| logccdf_ad_safe Beta/Enzyme forward                              |        |        |        |        |   22  allocs: 0.938 kB    |
| logcdf_ad_safe Skellam/ForwardDiff                               |        |        |        |        |    7  allocs: 0.266 kB    |
| pdf_ad_safe LogNormal/Enzyme forward                             |        |        |        |        |   20  allocs: 0.641 kB    |
| ccdf_ad_safe location-scale TDist/Mooncake forward               |        |        |        |        |  0.112 k allocs: 5.81 kB  |
| _gamma_cdf direct/ReverseDiff (tape)                             |        |        |        |        |   18  allocs: 0.719 kB    |
| cdf_ad_safe Beta/ForwardDiff                                     |        |        |        |        |    7  allocs: 0.266 kB    |
| cdf_ad_safe Skellam/ReverseDiff (compiled)                       |        |        |        |        |  0.08 k allocs: 3.53 kB   |
| logcdf_ad_safe Gamma/ForwardDiff                                 |        |        |        |        |    7  allocs: 0.266 kB    |
| logcdf_ad_safe Gamma/Mooncake forward                            |        |        |        |        |  0.074 k allocs: 4.03 kB  |
| logcdf GeneralizedGamma/Mooncake forward                         |        |        |        |        |  0.094 k allocs: 4.73 kB  |
| cdf_ad_safe location-scale TDist/Mooncake forward                |        |        |        |        |  0.112 k allocs: 5.81 kB  |
| logpdf Gamma at shape 1/Enzyme reverse                           |        |        |        |        |   2  allocs: 0.0781 kB    |
| pdf_ad_safe Weibull/ReverseDiff (compiled)                       |        |        |        |        |  0.265 k allocs: 11.1 kB  |
| logccdf_ad_safe LogNormal/Mooncake forward                       |        |        |        |        |  0.094 k allocs: 4.8 kB   |
| primal_distribution truncated window/Mooncake forward            |        |        |        |        |  0.097 k allocs: 4.91 kB  |
| fixed_draw pinned realisation/Enzyme forward                     |        |        |        |        |   20  allocs: 0.641 kB    |
| logcdf_ad_safe Weibull/Mooncake forward                          |        |        |        |        |  0.084 k allocs: 4.59 kB  |
| logpdf Gamma at shape 1/ForwardDiff                              |        |        |        |        |    7  allocs: 0.266 kB    |
| logccdf_ad_safe Skellam/ForwardDiff                              |        |        |        |        |    7  allocs: 0.266 kB    |
| ccdf_ad_safe GeneralizedGamma/ForwardDiff                        |        |        |        |        |    7  allocs: 0.359 kB    |
| ccdf_ad_safe TDist/Enzyme reverse                                |        |        |        |        |    8  allocs: 0.469 kB    |
| logccdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)          |        |        |        |        |  0.183 k allocs: 7.27 kB  |
| logsumexp_stream geometric/Enzyme forward                        |        |        |        |        |   16  allocs: 0.438 kB    |
| pdf_ad_safe Gamma/ReverseDiff (tape)                             |        |        |        |        |  0.298 k allocs: 12.1 kB  |
| cdf_ad_safe Beta/ReverseDiff (tape)                              |        |        |        |        |  0.085 k allocs: 3.58 kB  |
| ccdf_ad_safe GeneralizedGamma/Enzyme reverse                     |        |        |        |        |   2  allocs: 0.0781 kB    |
| pdf_ad_safe LogNormal/Mooncake forward                           |        |        |        |        |  0.08 k allocs: 4.25 kB   |
| logcdf_ad_safe Beta/Mooncake reverse                             |        |        |        |        |  0.218 k allocs: 27.1 kB  |
| pdf_ad_safe Weibull/Enzyme forward                               |        |        |        |        |   20  allocs: 0.641 kB    |
| cdf_ad_safe TDist/Enzyme reverse                                 |        |        |        |        |    8  allocs: 0.469 kB    |
| logcdf_ad_safe Weibull/ReverseDiff (tape)                        |        |        |        |        |  0.12 k allocs: 4.61 kB   |
| cdf_ad_safe Beta/Enzyme forward                                  |        |        |        |        |   20  allocs: 0.641 kB    |
| cdf_ad_safe TDist/Mooncake reverse                               |        |        |        |        |  0.215 k allocs: 18.7 kB  |
| ccdf_ad_safe TDist/ReverseDiff (compiled)                        |        |        |        |        |  0.206 k allocs: 8.94 kB  |
| logcdf_ad_safe location-scale TDist/ReverseDiff (tape)           |        |        |        |        |  0.371 k allocs: 15.1 kB  |
| ccdf_ad_safe LogNormal/Enzyme reverse                            |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe TDist/ReverseDiff (compiled)                     |        |        |        |        |  0.224 k allocs: 9.44 kB  |
| logccdf_ad_safe LogNormal/ReverseDiff (compiled)                 |        |        |        |        |  0.193 k allocs: 8.12 kB  |
| logccdf_ad_safe Beta/Mooncake forward                            |        |        |        |        |  0.082 k allocs: 5.23 kB  |
| ccdf_ad_safe Beta/ForwardDiff                                    |        |        |        |        |    7  allocs: 0.266 kB    |
| cdf_ad_safe TDist/Mooncake forward                               |        |        |        |        |  0.077 k allocs: 4.14 kB  |
| logccdf_ad_safe location-scale TDist/ReverseDiff (compiled)      |        |        |        |        |  0.395 k allocs: 15.8 kB  |
| nondifferentiable wrapped term/Mooncake forward                  |        |        |        |        |  0.058 k allocs: 2.95 kB  |
| logccdf_ad_safe Weibull/ReverseDiff (compiled)                   |        |        |        |        |  0.117 k allocs: 4.56 kB  |
| _skellam_cdf direct (k &gt;= 0)/Enzyme forward                   |        |        |        |        |   20  allocs: 0.641 kB    |
| _t_cdf direct/Enzyme forward                                     |        |        |        |        |   20  allocs: 0.641 kB    |
| logcdf_ad_safe Weibull/Mooncake reverse                          |        |        |        |        |  0.256 k allocs: 31.6 kB  |
| primal_distribution truncated window/ReverseDiff (tape)          |        |        |        |        |  0.082 k allocs: 3.19 kB  |
| nondifferentiable array argument/Enzyme forward                  |        |        |        |        |   22  allocs: 0.719 kB    |
| ad_eltype seeds a differentiable buffer/ForwardDiff              |        |        |        |        |    9  allocs: 0.438 kB    |
| cdf_ad_safe Skellam/ReverseDiff (tape)                           |        |        |        |        |  0.08 k allocs: 3.53 kB   |
| logcdf_ad_safe location-scale TDist/Enzyme reverse               |        |        |        |        |    3  allocs: 0.875 kB    |
| _t_cdf direct/Mooncake reverse                                   |        |        |        |        |  0.075 k allocs: 3.53 kB  |
| cdf_ad_safe Weibull/Mooncake reverse                             |        |        |        |        |  0.169 k allocs: 8.1 kB   |
| logccdf_ad_safe GeneralizedGamma/Enzyme forward                  |        |        |        |        |    22  allocs: 0.75 kB    |
| logpdf Gamma at shape 1/Mooncake forward                         |        |        |        |        |  0.087 k allocs: 4.7 kB   |
| nondifferentiable wrapped term/Enzyme reverse                    |        |        |        |        |   2  allocs: 0.0781 kB    |
| logcdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)           |        |        |        |        |  0.204 k allocs: 9.03 kB  |
| cdf_ad_safe LogNormal/Enzyme forward                             |        |        |        |        |   20  allocs: 0.641 kB    |
| logcdf_ad_safe location-scale TDist/Enzyme forward               |        |        |        |        |    22  allocs: 0.75 kB    |
| logccdf_ad_safe LogNormal/ForwardDiff                            |        |        |        |        |    7  allocs: 0.266 kB    |
| logsumexp_stream geometric/Mooncake forward                      |        |        |        |        |  0.059 k allocs: 3.03 kB  |
| pdf_ad_safe Weibull/ForwardDiff                                  |        |        |        |        |    7  allocs: 0.266 kB    |
| ccdf_ad_safe location-scale TDist/ReverseDiff (tape)             |        |        |        |        |  0.378 k allocs: 15.4 kB  |
| cdf_ad_safe location-scale TDist/Mooncake reverse                |        |        |        |        |  0.275 k allocs: 13.7 kB  |
| cdf_ad_safe TDist/Enzyme forward                                 |        |        |        |        |   16  allocs: 0.438 kB    |
| logccdf_ad_safe Gamma/ForwardDiff                                |        |        |        |        |    7  allocs: 0.266 kB    |
| logcdf_ad_safe TDist/Enzyme forward                              |        |        |        |        |   16  allocs: 0.438 kB    |
| ccdf_ad_safe GeneralizedGamma/Mooncake forward                   |        |        |        |        |  0.094 k allocs: 4.73 kB  |
| logcdf_ad_safe Beta/ReverseDiff (compiled)                       |        |        |        |        |  0.11 k allocs: 4.38 kB   |
| logcdf_ad_safe GeneralizedGamma/ForwardDiff                      |        |        |        |        |    7  allocs: 0.359 kB    |
| _gamma_cdf direct/ReverseDiff (compiled)                         |        |        |        |        |   18  allocs: 0.719 kB    |
| logcdf_ad_safe Weibull/Enzyme reverse                            |        |        |        |        |   2  allocs: 0.0781 kB    |
| _gamma_cdf direct/ForwardDiff                                    |        |        |        |        |    7  allocs: 0.359 kB    |
| _skellam_cdf direct (k &lt; 0)/Enzyme forward                    |        |        |        |        |   20  allocs: 0.641 kB    |
| logccdf_ad_safe LogNormal/Enzyme reverse                         |        |        |        |        |   2  allocs: 0.0781 kB    |
| ccdf_ad_safe Gamma/ReverseDiff (tape)                            |        |        |        |        |  0.097 k allocs: 4.02 kB  |
| nondifferentiable captured value/ReverseDiff (compiled)          |        |        |        |        |    28  allocs: 1.05 kB    |
| logcdf_ad_safe GeneralizedGamma/ReverseDiff (tape)               |        |        |        |        |  0.204 k allocs: 9.03 kB  |
| ccdf_ad_safe Gamma/Mooncake reverse                              |        |        |        |        |  0.213 k allocs: 25.9 kB  |
| _skellam_cdf direct (k &gt;= 0)/ReverseDiff (compiled)           |        |        |        |        |   17  allocs: 0.672 kB    |
| logccdf_ad_safe GeneralizedGamma/Mooncake forward                |        |        |        |        |  0.094 k allocs: 4.73 kB  |
| ccdf_ad_safe Weibull/Mooncake forward                            |        |        |        |        |  0.088 k allocs: 4.58 kB  |
| pdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                  |        |        |        |        |  0.468 k allocs: 18.4 kB  |
| logccdf_ad_safe TDist/Mooncake reverse                           |        |        |        |        |  0.234 k allocs: 19.8 kB  |
| logccdf_ad_safe GeneralizedGamma/Enzyme reverse                  |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe TDist/Mooncake forward                           |        |        |        |        |  0.086 k allocs: 4.53 kB  |
| ccdf_ad_safe LogNormal/Mooncake reverse                          |        |        |        |        |  0.234 k allocs: 24.2 kB  |
| ccdf_ad_safe TDist/Mooncake reverse                              |        |        |        |        |  0.215 k allocs: 18.7 kB  |
| _beta_cdf direct/ReverseDiff (compiled)                          |        |        |        |        |   18  allocs: 0.719 kB    |
| logcdf_ad_safe Skellam/Enzyme reverse                            |        |        |        |        |   2  allocs: 0.0781 kB    |
| nondifferentiable wrapped term/Enzyme forward                    |        |        |        |        |   20  allocs: 0.641 kB    |
| logcdf_ad_safe Skellam/Mooncake forward                          |        |        |        |        |   0.093 k allocs: 5 kB    |
| pdf_ad_safe Weibull/Mooncake forward                             |        |        |        |        |  0.087 k allocs: 4.7 kB   |
| primal_distribution truncated window/Enzyme reverse              |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Weibull/Mooncake forward                             |        |        |        |        |  0.088 k allocs: 4.58 kB  |
| nondifferentiable captured value/Enzyme forward                  |        |        |        |        |   20  allocs: 0.641 kB    |
| cdf_ad_safe location-scale TDist/ReverseDiff (tape)              |        |        |        |        |  0.353 k allocs: 14.6 kB  |
| cdf_ad_safe GeneralizedGamma/ForwardDiff                         |        |        |        |        |    7  allocs: 0.359 kB    |
| ad_eltype seeds a differentiable buffer/ReverseDiff (tape)       |        |        |        |        |  0.115 k allocs: 4.62 kB  |
| ccdf_ad_safe LogNormal/Enzyme forward                            |        |        |        |        |   20  allocs: 0.641 kB    |
| logccdf_ad_safe TDist/ForwardDiff                                |        |        |        |        |    7  allocs: 0.203 kB    |
| logcdf GeneralizedGamma/Mooncake reverse                         |        |        |        |        |  0.196 k allocs: 9.65 kB  |
| logcdf_ad_safe Skellam/Enzyme forward                            |        |        |        |        |   20  allocs: 0.641 kB    |
| logsumexp_stream geometric/Enzyme reverse                        |        |        |        |        |   2  allocs: 0.0625 kB    |
| fixed_draw pinned realisation/ReverseDiff (compiled)             |        |        |        |        |   22  allocs: 0.812 kB    |
| ccdf_ad_safe TDist/Mooncake forward                              |        |        |        |        |  0.077 k allocs: 4.14 kB  |
| cdf_ad_safe location-scale TDist/Enzyme reverse                  |        |        |        |        |    3  allocs: 0.609 kB    |
| logccdf_ad_safe Gamma/Enzyme reverse                             |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Skellam/Enzyme reverse                               |        |        |        |        |   2  allocs: 0.0781 kB    |
| ad_eltype seeds a differentiable buffer/Mooncake reverse         |        |        |        |        |  0.098 k allocs: 5.6 kB   |
| _beta_cdf direct/Enzyme reverse                                  |        |        |        |        |   2  allocs: 0.0781 kB    |
| nondifferentiable captured value/Enzyme reverse                  |        |        |        |        |   2  allocs: 0.0781 kB    |
| ccdf_ad_safe Skellam/ForwardDiff                                 |        |        |        |        |    7  allocs: 0.266 kB    |
| logcdf_ad_safe LogNormal/ForwardDiff                             |        |        |        |        |    7  allocs: 0.266 kB    |
| ccdf_ad_safe LogNormal/ReverseDiff (tape)                        |        |        |        |        |  0.144 k allocs: 5.48 kB  |
| cdf_ad_safe Beta/Mooncake forward                                |        |        |        |        |  0.082 k allocs: 5.23 kB  |
| ad_eltype seeds a differentiable buffer/ReverseDiff (compiled)   |        |        |        |        |  0.115 k allocs: 4.62 kB  |
| ccdf_ad_safe location-scale TDist/ForwardDiff                    |        |        |        |        |    7  allocs: 0.359 kB    |
| logcdf_ad_safe Beta/Enzyme reverse                               |        |        |        |        |    4  allocs: 0.375 kB    |
| _beta_cdf direct/Mooncake reverse                                |        |        |        |        |  0.063 k allocs: 2.9 kB   |
| cdf_ad_safe TDist/ReverseDiff (compiled)                         |        |        |        |        |  0.206 k allocs: 8.94 kB  |
| nondifferentiable array argument/ReverseDiff (tape)              |        |        |        |        |   24  allocs: 0.891 kB    |
| logccdf_ad_safe LogNormal/ReverseDiff (tape)                     |        |        |        |        |  0.193 k allocs: 8.12 kB  |
| pdf_ad_safe Gamma/Enzyme forward                                 |        |        |        |        |   20  allocs: 0.641 kB    |
| primal_distribution left-truncated window/ForwardDiff            |        |        |        |        |    7  allocs: 0.266 kB    |
| logccdf_ad_safe LogNormal/Mooncake reverse                       |        |        |        |        |  0.216 k allocs: 9.9 kB   |
| cdf_ad_safe Beta/Mooncake reverse                                |        |        |        |        |  0.217 k allocs: 26.9 kB  |
| primal_distribution left-truncated window/Enzyme reverse         |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe Weibull/Enzyme forward                               |        |        |        |        |   20  allocs: 0.641 kB    |
| cdf_ad_safe Weibull/ForwardDiff                                  |        |        |        |        |    7  allocs: 0.266 kB    |
| primal_distribution left-truncated window/Mooncake forward       |        |        |        |        |  0.083 k allocs: 4.12 kB  |
| logccdf_ad_safe Skellam/Mooncake forward                         |        |        |        |        |   0.093 k allocs: 5 kB    |
| _gamma_cdf direct/Mooncake forward                               |        |        |        |        |  0.064 k allocs: 3.11 kB  |
| logcdf_ad_safe Weibull/ReverseDiff (compiled)                    |        |        |        |        |  0.12 k allocs: 4.61 kB   |
| cdf_ad_safe Gamma/Enzyme forward                                 |        |        |        |        |   20  allocs: 0.641 kB    |
| ccdf_ad_safe Weibull/Enzyme forward                              |        |        |        |        |   20  allocs: 0.641 kB    |
| logccdf_ad_safe Beta/Mooncake reverse                            |        |        |        |        |  0.218 k allocs: 27.1 kB  |
| _skellam_cdf direct (k &gt;= 0)/Enzyme reverse                   |        |        |        |        |   2  allocs: 0.0781 kB    |
| logcdf_ad_safe LogNormal/Enzyme forward                          |        |        |        |        |   20  allocs: 0.641 kB    |
| fixed_draw pinned realisation/Mooncake reverse                   |        |        |        |        |  0.058 k allocs: 2.57 kB  |
| _t_cdf direct/ReverseDiff (compiled)                             |        |        |        |        |  0.045 k allocs: 1.77 kB  |
| logccdf_ad_safe TDist/ReverseDiff (tape)                         |        |        |        |        |  0.224 k allocs: 9.44 kB  |
| pdf_ad_safe LogNormal/ForwardDiff                                |        |        |        |        |    7  allocs: 0.266 kB    |
| logpdf Gamma at shape 1/ReverseDiff (tape)                       |        |        |        |        |  0.278 k allocs: 11.5 kB  |
| primal_distribution truncated window/ForwardDiff                 |        |        |        |        |    7  allocs: 0.266 kB    |
| primal_distribution truncated window/ReverseDiff (compiled)      |        |        |        |        |  0.082 k allocs: 3.19 kB  |
| pdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)              |        |        |        |        |  0.468 k allocs: 18.4 kB  |
| ccdf_ad_safe TDist/ForwardDiff                                   |        |        |        |        |    7  allocs: 0.203 kB    |
| cdf_ad_safe Gamma/ReverseDiff (compiled)                         |        |        |        |        |  0.071 k allocs: 2.78 kB  |
| _skellam_cdf direct (k &gt;= 0)/ForwardDiff                      |        |        |        |        |    7  allocs: 0.266 kB    |
| logcdf_ad_safe Gamma/Enzyme reverse                              |        |        |        |        |   2  allocs: 0.0781 kB    |
| ccdf_ad_safe location-scale TDist/Enzyme reverse                 |        |        |        |        |    3  allocs: 0.609 kB    |
| ccdf_ad_safe Weibull/ReverseDiff (compiled)                      |        |        |        |        |  0.137 k allocs: 5.19 kB  |
| cdf_ad_safe GeneralizedGamma/Enzyme forward                      |        |        |        |        |    22  allocs: 0.75 kB    |
| logcdf_ad_safe GeneralizedGamma/Enzyme reverse                   |        |        |        |        |   2  allocs: 0.0781 kB    |
| ccdf_ad_safe Skellam/ReverseDiff (compiled)                      |        |        |        |        |  0.089 k allocs: 3.86 kB  |
| nondifferentiable captured value/ReverseDiff (tape)              |        |        |        |        |    28  allocs: 1.05 kB    |
| ccdf_ad_safe TDist/Enzyme forward                                |        |        |        |        |   16  allocs: 0.438 kB    |
| ccdf_ad_safe location-scale TDist/Enzyme forward                 |        |        |        |        |    22  allocs: 0.75 kB    |
| nondifferentiable array argument/ForwardDiff                     |        |        |        |        |    9  allocs: 0.344 kB    |
| logcdf_ad_safe TDist/ForwardDiff                                 |        |        |        |        |    7  allocs: 0.203 kB    |
| cdf_ad_safe location-scale TDist/Enzyme forward                  |        |        |        |        |    22  allocs: 0.75 kB    |
| logcdf_ad_safe location-scale TDist/Mooncake reverse             |        |        |        |        |  0.278 k allocs: 14.2 kB  |
| logpdf Gamma at shape 1/ReverseDiff (compiled)                   |        |        |        |        |  0.278 k allocs: 11.5 kB  |
| _skellam_cdf direct (k &lt; 0)/ForwardDiff                       |        |        |        |        |    7  allocs: 0.266 kB    |
| ccdf_ad_safe Beta/ReverseDiff (tape)                             |        |        |        |        |  0.115 k allocs: 4.7 kB   |
| logcdf_ad_safe Beta/ForwardDiff                                  |        |        |        |        |    7  allocs: 0.266 kB    |
| ccdf_ad_safe Weibull/ForwardDiff                                 |        |        |        |        |    7  allocs: 0.266 kB    |
| pdf_ad_safe LogNormal/Enzyme reverse                             |        |        |        |        |   2  allocs: 0.0781 kB    |
| cdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                  |        |        |        |        |  0.183 k allocs: 7.27 kB  |
| cdf_ad_safe LogNormal/Enzyme reverse                             |        |        |        |        |   2  allocs: 0.0781 kB    |
| logccdf_ad_safe Weibull/ForwardDiff                              |        |        |        |        |    7  allocs: 0.266 kB    |
| logccdf_ad_safe location-scale TDist/Enzyme reverse              |        |        |        |        |    3  allocs: 0.875 kB    |
| logccdf_ad_safe Beta/ForwardDiff                                 |        |        |        |        |    7  allocs: 0.266 kB    |

## time_to_load

### Time

| Benchmark    |      v0.2.3      |      v0.2.2      |     v0.2.1     |     v0.2.0      | c09070014c23d2... |
|:------------ |:----------------:|:----------------:|:--------------:|:---------------:|:-----------------:|
| time_to_load | 0.486 ± 0.0043 s | 0.485 ± 0.0051 s | 0.49 ± 0.005 s | 0.483 ± 0.005 s |  0.484 ± 0.003 s  |

### Memory

| Benchmark    |        v0.2.3         |        v0.2.2         |        v0.2.1         |        v0.2.0         |   c09070014c23d2...   |
|:------------ |:---------------------:|:---------------------:|:---------------------:|:---------------------:|:---------------------:|
| time_to_load | 0.2 k allocs: 11.7 kB | 0.2 k allocs: 11.7 kB | 0.2 k allocs: 11.7 kB | 0.2 k allocs: 11.7 kB | 0.2 k allocs: 11.7 kB |

## Per-benchmark timelines

&lt;details&gt; &lt;summary&gt;Show 2 plots&lt;/summary&gt;

&lt;/details&gt;

## About these benchmarks

Benchmarks for the AD-safe machinery, reading the analytic gamma-CDF hooks against the bare `Distributions.jl` functions and timing the per-backend gradients of each hook.

## Quick start

Install the `benchpkg` CLI once:

```bash
task benchmark-install
# Or: julia -e 'using Pkg; Pkg.add("AirspeedVelocity")'
```

then run the suite:

```bash
# Benchmark current state
task benchmark

# Compare main branch vs current state
task benchmark-compare

# Filter to specific benchmarks
task benchmark -- --filter=Hooks
task benchmark-compare -- --filter="AD gradients"
```

## Benchmark structure

```
Baseline/
  Gamma/               (cdf, logcdf, ccdf, logccdf, pdf)

Hooks/
  Gamma/               (cdf_ad_safe, logcdf_ad_safe, ccdf_ad_safe,
                        logccdf_ad_safe, pdf_ad_safe — analytic path)
  Normal (fall-through)/ (cdf_ad_safe, logcdf_ad_safe, pdf_ad_safe —
                        generic method, collapses to Distributions)
  _gamma_cdf/          (scalar, broadcast)

AD gradients/
  <every test/ADFixtures scenario>/
    ForwardDiff, ReverseDiff (tape), Enzyme forward, Enzyme reverse,
    Mooncake forward, Mooncake reverse
```

## Primal cost and gradient cost

The `Baseline` group times the stock `Distributions.jl` functions each hook wraps. On a `Gamma` the hooks route through the analytic gamma-CDF path (`_gamma_cdf`) rather than `SpecialFunctions.gamma_inc`, so the gap between `Hooks/Gamma` and `Baseline/Gamma` is the cost of the AD-safe detour on a plain (non-AD) call. On a `Normal` the generic method falls straight through to Distributions, so `Hooks/Normal (fall-through)` should sit on top of the baseline with no measurable overhead.

The `AD gradients` group is the point of the package: it times `DifferentiationInterface.gradient` for every scenario in `test/ADFixtures` across the ForwardDiff, ReverseDiff, Enzyme, and Mooncake backends, which is where the analytic derivative rules earn their keep.

## CI integration

Pull requests benchmark head and base in separate jobs via the [benchmark workflow](https://github.com/EpiAware/EpiAwareADTools.jl/blob/main/.github/workflows/benchmark.yaml) and post a single comparison comment. Pushes to `main` and tagged releases append to the performance history below.
