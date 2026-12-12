# Performance over time

How `EpiAwareADTools`'s benchmark suites have moved across recent revisions: an overall summary across the package first, then one section per suite.

## Summary

Each benchmark suite's headline timing across recent revisions.

| Suite        | Median ratio | Trend | Status |
|:------------ |:------------:|:-----:|:------:|
| Baseline     |     1.01     |   →   |   ok   |
| Hooks        |     1.0      |   →   |   ok   |
| AD gradients |     n/a      |   →   |  n/a   |
| time_to_load |     1.0      |   →   |   ok   |

_Ratio: latest vs oldest shown revision (1.00 = no change, higher = slower/larger). ⚠ reg = at/above the regression threshold._

![Overall benchmark trend](overall_trend.png)

_Tables below show the most recent 5 revisions, columns labelled by commit date._

## Baseline

### Time

| Benchmark     |     v0.2.3      |     v0.2.2      |     v0.2.1      |     v0.2.0      | 288e181ddb874c... |
|:------------- |:---------------:|:---------------:|:---------------:|:---------------:|:-----------------:|
| Beta/ccdf     |  15.9 ± 3.6 μs  |  15.8 ± 3.5 μs  |  15.9 ± 3.6 μs  |  15.8 ± 3.6 μs  |   15.7 ± 3.4 μs   |
| Beta/cdf      |  15.9 ± 3.6 μs  |  15.8 ± 3.6 μs  |   16 ± 3.7 μs   |  15.9 ± 3.7 μs  |   15.6 ± 3.3 μs   |
| Beta/logccdf  |   18 ± 3.5 μs   |  17.8 ± 3.5 μs  |   18 ± 3.6 μs   |   18 ± 3.5 μs   |   17.9 ± 3.5 μs   |
| Beta/logcdf   |  18.2 ± 3.5 μs  |  18.2 ± 3.6 μs  |  19.2 ± 3.6 μs  |  18.3 ± 3.7 μs  |   18.2 ± 1.7 μs   |
| Beta/pdf      |  6.6 ± 0.13 μs  | 6.58 ± 0.15 μs  |  6.6 ± 0.13 μs  | 6.61 ± 0.14 μs  |  6.67 ± 0.15 μs   |
| Gamma/ccdf    | 3.12 ± 0.089 μs | 3.12 ± 0.092 μs | 3.13 ± 0.099 μs | 3.12 ± 0.095 μs |  3.22 ± 0.11 μs   |
| Gamma/cdf     | 3.12 ± 0.098 μs | 3.12 ± 0.093 μs |  3.13 ± 0.1 μs  | 3.12 ± 0.098 μs |  3.22 ± 0.11 μs   |
| Gamma/logccdf |  5.39 ± 0.1 μs  | 5.36 ± 0.11 μs  | 5.36 ± 0.11 μs  |  5.36 ± 0.1 μs  |  5.39 ± 0.13 μs   |
| Gamma/logcdf  | 5.05 ± 0.12 μs  | 5.05 ± 0.11 μs  | 5.03 ± 0.12 μs  | 5.06 ± 0.11 μs  |  5.06 ± 0.14 μs   |
| Gamma/pdf     | 3.78 ± 0.13 μs  |  3.6 ± 0.11 μs  | 3.62 ± 0.13 μs  | 3.61 ± 0.12 μs  |  3.61 ± 0.14 μs   |

### Memory

| Benchmark     |        v0.2.3        |        v0.2.2        |        v0.2.1        |        v0.2.0        |  288e181ddb874c...   |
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

| Benchmark                            |      v0.2.3      |      v0.2.2      |      v0.2.1      |      v0.2.0      | 288e181ddb874c... |
|:------------------------------------ |:----------------:|:----------------:|:----------------:|:----------------:|:-----------------:|
| Beta/ccdf_ad_safe                    |  10.8 ± 3.4 μs   |  10.9 ± 3.3 μs   |  10.9 ± 3.4 μs   |  10.9 ± 3.4 μs   |   10.7 ± 3.1 μs   |
| Beta/cdf_ad_safe                     |  10.7 ± 3.3 μs   |  10.8 ± 3.3 μs   |  10.8 ± 3.4 μs   |  10.8 ± 3.2 μs   |   10.7 ± 3.2 μs   |
| Beta/logccdf_ad_safe                 |  12.3 ± 3.3 μs   |  12.3 ± 3.3 μs   |  12.2 ± 3.2 μs   |  12.2 ± 3.3 μs   |   12.1 ± 3.1 μs   |
| Beta/logcdf_ad_safe                  |  12.4 ± 3.4 μs   |  12.3 ± 3.3 μs   |  12.3 ± 3.2 μs   |  12.3 ± 3.3 μs   |   12.2 ± 3.2 μs   |
| Beta/pdf_ad_safe                     | 4.09 ± 0.021 μs  | 4.08 ± 0.012 μs  | 4.08 ± 0.013 μs  | 4.09 ± 0.021 μs  |  4.09 ± 0.027 μs  |
| Gamma/ccdf_ad_safe                   |  2.17 ± 0.03 μs  |  2.19 ± 0.98 μs  | 2.17 ± 0.029 μs  | 2.17 ± 0.031 μs  |  2.17 ± 0.034 μs  |
| Gamma/cdf_ad_safe                    | 2.11 ± 0.032 μs  | 2.11 ± 0.029 μs  | 2.11 ± 0.029 μs  |  2.1 ± 0.029 μs  |  2.11 ± 0.034 μs  |
| Gamma/logccdf_ad_safe                | 3.95 ± 0.031 μs  | 3.95 ± 0.032 μs  | 3.95 ± 0.032 μs  |  3.95 ± 0.03 μs  |  3.95 ± 0.031 μs  |
| Gamma/logcdf_ad_safe                 | 3.53 ± 0.029 μs  |  3.53 ± 0.03 μs  |  3.53 ± 0.03 μs  |  3.53 ± 0.03 μs  |  3.53 ± 0.031 μs  |
| Gamma/pdf_ad_safe                    | 2.27 ± 0.049 μs  | 2.27 ± 0.051 μs  | 2.27 ± 0.016 μs  | 2.27 ± 0.013 μs  |  2.27 ± 0.014 μs  |
| Normal (fall-through)/cdf_ad_safe    | 0.972 ± 0.021 μs | 0.978 ± 0.023 μs | 0.974 ± 0.016 μs | 0.973 ± 0.017 μs |   1 ± 0.026 μs    |
| Normal (fall-through)/logcdf_ad_safe | 2.57 ± 0.032 μs  | 2.56 ± 0.046 μs  | 2.57 ± 0.041 μs  | 2.56 ± 0.033 μs  |  2.57 ± 0.06 μs   |
| Normal (fall-through)/pdf_ad_safe    | 0.465 ± 0.003 μs | 0.465 ± 0.003 μs | 0.465 ± 0.003 μs | 0.465 ± 0.003 μs | 0.465 ± 0.004 μs  |
| _beta_cdf/broadcast                  |  10.7 ± 3.3 μs   |  10.8 ± 3.3 μs   |  10.8 ± 3.4 μs   |  10.9 ± 3.4 μs   |    10.7 ± 3 μs    |
| _beta_cdf/scalar                     | 0.068 ± 0.001 μs | 0.07 ± 0.001 μs  | 0.07 ± 0.001 μs  | 0.07 ± 0.001 μs  |  0.07 ± 0.008 μs  |
| _gamma_cdf/broadcast                 |  2.1 ± 0.031 μs  |  2.1 ± 0.03 μs   |  2.1 ± 0.03 μs   |  2.1 ± 0.034 μs  |  2.1 ± 0.032 μs   |
| _gamma_cdf/scalar                    |    22 ± 0 ns     |    22 ± 0 ns     |    22 ± 0 ns     |    22 ± 0 ns     |     22 ± 0 ns     |

### Memory

| Benchmark                            |        v0.2.3        |        v0.2.2        |        v0.2.1        |        v0.2.0        |  288e181ddb874c...   |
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

| Benchmark                                                        | v0.2.3 | v0.2.2 | v0.2.1 | v0.2.0 | 288e181ddb874c...  |
|:---------------------------------------------------------------- |:------:|:------:|:------:|:------:|:------------------:|
| logcdf_ad_safe Skellam/Mooncake reverse                          |        |        |        |        | 0.0755 ± 0.0053 ms |
| ccdf_ad_safe Skellam/ReverseDiff (tape)                          |        |        |        |        |    31 ± 0.73 μs    |
| logccdf_ad_safe location-scale TDist/Mooncake forward            |        |        |        |        |   21.1 ± 1.2 μs    |
| nondifferentiable captured value/ForwardDiff                     |        |        |        |        |  0.377 ± 0.022 μs  |
| primal_distribution left-truncated window/ReverseDiff (compiled) |        |        |        |        |   3.31 ± 0.36 μs   |
| _t_cdf direct/ForwardDiff                                        |        |        |        |        |  1.05 ± 0.014 μs   |
| logccdf_ad_safe GeneralizedGamma/Mooncake reverse                |        |        |        |        |   14.2 ± 0.78 μs   |
| ccdf_ad_safe Beta/Mooncake forward                               |        |        |        |        |   12.6 ± 0.56 μs   |
| _gamma_cdf direct/Enzyme forward                                 |        |        |        |        |   4.82 ± 0.12 μs   |
| cdf_ad_safe location-scale TDist/ForwardDiff                     |        |        |        |        |   2.94 ± 0.19 μs   |
| pdf_ad_safe GeneralizedGamma/ForwardDiff                         |        |        |        |        |  1.28 ± 0.046 μs   |
| logcdf_ad_safe LogNormal/Mooncake reverse                        |        |        |        |        |   13.5 ± 0.79 μs   |
| pdf_ad_safe LogNormal/Mooncake reverse                           |        |        |        |        |   18.5 ± 3.9 μs    |
| pdf_ad_safe Beta/ReverseDiff (tape)                              |        |        |        |        |    18.7 ± 1 μs     |
| logcdf_ad_safe Skellam/ReverseDiff (compiled)                    |        |        |        |        |   30.8 ± 1.2 μs    |
| logcdf_ad_safe Gamma/ReverseDiff (tape)                          |        |        |        |        |   5.05 ± 0.5 μs    |
| ad_eltype seeds a differentiable buffer/Enzyme reverse           |        |        |        |        |  0.083 ± 0.007 μs  |
| ad_eltype seeds a differentiable buffer/Mooncake forward         |        |        |        |        |   4.27 ± 0.35 μs   |
| ccdf_ad_safe Gamma/Enzyme forward                                |        |        |        |        |   5.55 ± 0.19 μs   |
| logccdf_ad_safe Weibull/ReverseDiff (tape)                       |        |        |        |        |   5.22 ± 0.56 μs   |
| ccdf_ad_safe Beta/ReverseDiff (compiled)                         |        |        |        |        |   9.07 ± 0.53 μs   |
| pdf_ad_safe GeneralizedGamma/Enzyme forward                      |        |        |        |        |   5.65 ± 0.31 μs   |
| logsumexp_stream geometric/ForwardDiff                           |        |        |        |        |  1.58 ± 0.014 μs   |
| _t_cdf direct/ReverseDiff (tape)                                 |        |        |        |        |   3.21 ± 0.26 μs   |
| _skellam_cdf direct (k &gt;= 0)/Mooncake reverse                 |        |        |        |        |   12.5 ± 0.35 μs   |
| pdf_ad_safe Beta/ForwardDiff                                     |        |        |        |        |  1.07 ± 0.029 μs   |
| logccdf_ad_safe Weibull/Mooncake forward                         |        |        |        |        |   6.09 ± 0.52 μs   |
| nondifferentiable array argument/Mooncake reverse                |        |        |        |        |   3.86 ± 0.37 μs   |
| ccdf_ad_safe Gamma/Mooncake forward                              |        |        |        |        |   8.08 ± 0.43 μs   |
| cdf_ad_safe Weibull/Enzyme reverse                               |        |        |        |        |  0.225 ± 0.007 μs  |
| cdf_ad_safe Gamma/Enzyme reverse                                 |        |        |        |        |  1.03 ± 0.038 μs   |
| logcdf_ad_safe LogNormal/ReverseDiff (compiled)                  |        |        |        |        |   10.9 ± 0.78 μs   |
| nondifferentiable wrapped term/ReverseDiff (tape)                |        |        |        |        |  0.795 ± 0.055 μs  |
| logcdf_ad_safe location-scale TDist/ReverseDiff (compiled)       |        |        |        |        |   25.4 ± 1.3 μs    |
| logccdf_ad_safe Skellam/Mooncake reverse                         |        |        |        |        | 0.0756 ± 0.0052 ms |
| logcdf_ad_safe TDist/Mooncake forward                            |        |        |        |        |   12.5 ± 0.58 μs   |
| cdf_ad_safe Gamma/ReverseDiff (tape)                             |        |        |        |        |   4.56 ± 0.6 μs    |
| logcdf_ad_safe GeneralizedGamma/Mooncake forward                 |        |        |        |        |   16.9 ± 0.58 μs   |
| cdf_ad_safe location-scale TDist/ReverseDiff (compiled)          |        |        |        |        |   25.3 ± 1.8 μs    |
| ccdf_ad_safe GeneralizedGamma/Enzyme forward                     |        |        |        |        |   6.64 ± 0.12 μs   |
| logcdf GeneralizedGamma/ReverseDiff (compiled)                   |        |        |        |        |   13.1 ± 0.83 μs   |
| pdf_ad_safe Gamma/Mooncake reverse                               |        |        |        |        |    23.5 ± 3 μs     |
| logccdf_ad_safe Beta/ReverseDiff (tape)                          |        |        |        |        |   7.87 ± 0.62 μs   |
| logcdf_ad_safe GeneralizedGamma/Enzyme forward                   |        |        |        |        |   7.37 ± 0.28 μs   |
| cdf_ad_safe LogNormal/ReverseDiff (tape)                         |        |        |        |        |   8.41 ± 0.59 μs   |
| ccdf_ad_safe Weibull/Enzyme reverse                              |        |        |        |        |  0.205 ± 0.005 μs  |
| logcdf GeneralizedGamma/ReverseDiff (tape)                       |        |        |        |        |   13.2 ± 0.77 μs   |
| ccdf_ad_safe Skellam/Enzyme reverse                              |        |        |        |        |    26 ± 0.85 μs    |
| ccdf_ad_safe GeneralizedGamma/Mooncake reverse                   |        |        |        |        |   14.3 ± 1.1 μs    |
| pdf_ad_safe Gamma/ReverseDiff (compiled)                         |        |        |        |        |   14.9 ± 1.1 μs    |
| logcdf_ad_safe TDist/Enzyme reverse                              |        |        |        |        |   2.71 ± 0.11 μs   |
| logccdf_ad_safe Skellam/Enzyme forward                           |        |        |        |        | 0.0516 ± 0.0017 ms |
| logccdf_ad_safe Gamma/Mooncake forward                           |        |        |        |        |   8.62 ± 0.4 μs    |
| _skellam_cdf direct (k &lt; 0)/Mooncake reverse                  |        |        |        |        |   13.7 ± 0.62 μs   |
| logcdf_ad_safe Weibull/ForwardDiff                               |        |        |        |        |  0.591 ± 0.011 μs  |
| nondifferentiable array argument/Mooncake forward                |        |        |        |        |   4.38 ± 0.4 μs    |
| ad_eltype seeds a differentiable buffer/Enzyme forward           |        |        |        |        |   4.57 ± 0.1 μs    |
| logcdf_ad_safe Gamma/ReverseDiff (compiled)                      |        |        |        |        |   4.83 ± 0.56 μs   |
| pdf_ad_safe Beta/ReverseDiff (compiled)                          |        |        |        |        |    18.7 ± 1 μs     |
| _skellam_cdf direct (k &lt; 0)/Enzyme reverse                    |        |        |        |        |   4.49 ± 0.26 μs   |
| ccdf_ad_safe Gamma/ReverseDiff (compiled)                        |        |        |        |        |   6.32 ± 0.32 μs   |
| ccdf_ad_safe TDist/ReverseDiff (tape)                            |        |        |        |        |   15.5 ± 0.67 μs   |
| fixed_draw pinned realisation/Enzyme reverse                     |        |        |        |        |  0.048 ± 0.004 μs  |
| logsumexp_stream geometric/Mooncake reverse                      |        |        |        |        |   12.2 ± 2.2 μs    |
| logccdf_ad_safe Weibull/Mooncake reverse                         |        |        |        |        |   17.1 ± 2.6 μs    |
| _skellam_cdf direct (k &lt; 0)/ReverseDiff (compiled)            |        |        |        |        |  5.14 ± 0.093 μs   |
| cdf_ad_safe Beta/ReverseDiff (compiled)                          |        |        |        |        |   7.25 ± 0.42 μs   |
| cdf_ad_safe Gamma/ForwardDiff                                    |        |        |        |        |  1.38 ± 0.042 μs   |
| _beta_cdf direct/Mooncake forward                                |        |        |        |        |   5.65 ± 0.31 μs   |
| logcdf_ad_safe location-scale TDist/ForwardDiff                  |        |        |        |        |  3.15 ± 0.029 μs   |
| logccdf_ad_safe Weibull/Enzyme reverse                           |        |        |        |        |  0.189 ± 0.004 μs  |
| logccdf_ad_safe TDist/Enzyme reverse                             |        |        |        |        |   2.65 ± 0.17 μs   |
| logccdf_ad_safe location-scale TDist/ForwardDiff                 |        |        |        |        |   3.08 ± 0.11 μs   |
| primal_distribution truncated window/Enzyme forward              |        |        |        |        |  4.75 ± 0.073 μs   |
| logsumexp_stream geometric/ReverseDiff (compiled)                |        |        |        |        |  0.083 ± 0.016 ms  |
| logcdf_ad_safe LogNormal/Enzyme reverse                          |        |        |        |        |  0.362 ± 0.013 μs  |
| logccdf_ad_safe Gamma/Enzyme forward                             |        |        |        |        |   5.68 ± 0.21 μs   |
| pdf_ad_safe Weibull/Mooncake reverse                             |        |        |        |        |   23.5 ± 3.5 μs    |
| ccdf_ad_safe Beta/Enzyme forward                                 |        |        |        |        |  7.25 ± 0.087 μs   |
| _gamma_cdf direct/Mooncake reverse                               |        |        |        |        |   4.42 ± 0.34 μs   |
| cdf_ad_safe GeneralizedGamma/Mooncake forward                    |        |        |        |        |   16.7 ± 0.64 μs   |
| logccdf_ad_safe Gamma/ReverseDiff (tape)                         |        |        |        |        |   4.79 ± 0.41 μs   |
| logccdf_ad_safe GeneralizedGamma/ForwardDiff                     |        |        |        |        |  2.46 ± 0.031 μs   |
| _skellam_cdf direct (k &gt;= 0)/Mooncake forward                 |        |        |        |        |   19.5 ± 0.73 μs   |
| pdf_ad_safe GeneralizedGamma/Mooncake forward                    |        |        |        |        |   15.2 ± 0.85 μs   |
| nondifferentiable wrapped term/ReverseDiff (compiled)            |        |        |        |        |  0.815 ± 0.059 μs  |
| cdf_ad_safe Beta/Enzyme reverse                                  |        |        |        |        |  2.58 ± 0.086 μs   |
| pdf_ad_safe LogNormal/ReverseDiff (tape)                         |        |        |        |        |    12 ± 0.88 μs    |
| cdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)              |        |        |        |        |   12.5 ± 0.86 μs   |
| cdf_ad_safe Skellam/Mooncake reverse                             |        |        |        |        | 0.0736 ± 0.0048 ms |
| ccdf_ad_safe Skellam/Enzyme forward                              |        |        |        |        |   30.3 ± 0.96 μs   |
| pdf_ad_safe LogNormal/ReverseDiff (compiled)                     |        |        |        |        |    12 ± 0.81 μs    |
| ccdf_ad_safe LogNormal/Mooncake forward                          |        |        |        |        |   8.76 ± 0.52 μs   |
| ccdf_ad_safe Weibull/ReverseDiff (tape)                          |        |        |        |        |   6.04 ± 0.57 μs   |
| nondifferentiable wrapped term/ForwardDiff                       |        |        |        |        |  0.339 ± 0.011 μs  |
| cdf_ad_safe Skellam/Enzyme forward                               |        |        |        |        |   29.4 ± 1.8 μs    |
| pdf_ad_safe Beta/Enzyme reverse                                  |        |        |        |        |   2.47 ± 0.26 μs   |
| pdf_ad_safe GeneralizedGamma/Mooncake reverse                    |        |        |        |        |   15.4 ± 0.87 μs   |
| cdf_ad_safe LogNormal/Mooncake reverse                           |        |        |        |        |   18.3 ± 4.5 μs    |
| _t_cdf direct/Mooncake forward                                   |        |        |        |        |   6.99 ± 0.3 μs    |
| logccdf_ad_safe LogNormal/Enzyme forward                         |        |        |        |        |   4.71 ± 0.15 μs   |
| ccdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                 |        |        |        |        |   14.8 ± 0.92 μs   |
| cdf_ad_safe TDist/ForwardDiff                                    |        |        |        |        |   2.4 ± 0.022 μs   |
| logccdf_ad_safe Gamma/ReverseDiff (compiled)                     |        |        |        |        |   4.79 ± 0.38 μs   |
| logpdf Gamma at shape 1/Enzyme forward                           |        |        |        |        |   4.73 ± 0.16 μs   |
| logcdf_ad_safe Weibull/Enzyme forward                            |        |        |        |        |   4.64 ± 0.17 μs   |
| logccdf_ad_safe location-scale TDist/Enzyme forward              |        |        |        |        |   7.33 ± 0.37 μs   |
| logccdf_ad_safe Skellam/ReverseDiff (tape)                       |        |        |        |        |   30.9 ± 0.86 μs   |
| logcdf_ad_safe TDist/ReverseDiff (compiled)                      |        |        |        |        |   15.3 ± 0.82 μs   |
| fixed_draw pinned realisation/Mooncake forward                   |        |        |        |        |   4.09 ± 0.3 μs    |
| logccdf_ad_safe location-scale TDist/ReverseDiff (tape)          |        |        |        |        |   25.1 ± 1.6 μs    |
| ccdf_ad_safe Gamma/Enzyme reverse                                |        |        |        |        |  1.01 ± 0.014 μs   |
| logccdf_ad_safe Skellam/Enzyme reverse                           |        |        |        |        | 0.0468 ± 0.0016 ms |
| cdf_ad_safe Gamma/Mooncake reverse                               |        |        |        |        |   18.9 ± 2.5 μs    |
| logcdf_ad_safe Gamma/Mooncake reverse                            |        |        |        |        |   19.1 ± 2.7 μs    |
| cdf_ad_safe GeneralizedGamma/Mooncake reverse                    |        |        |        |        |   14.4 ± 0.91 μs   |
| logcdf_ad_safe location-scale TDist/Mooncake forward             |        |        |        |        |   21.5 ± 0.86 μs   |
| logcdf_ad_safe TDist/Mooncake reverse                            |        |        |        |        |    21 ± 4.3 μs     |
| ccdf_ad_safe location-scale TDist/ReverseDiff (compiled)         |        |        |        |        |   26.1 ± 1.5 μs    |
| cdf_ad_safe Skellam/ForwardDiff                                  |        |        |        |        |   25.8 ± 0.16 μs   |
| ccdf_ad_safe LogNormal/ReverseDiff (compiled)                    |        |        |        |        |   8.31 ± 0.72 μs   |
| logcdf_ad_safe TDist/ReverseDiff (tape)                          |        |        |        |        |   15.4 ± 0.85 μs   |
| nondifferentiable captured value/Mooncake forward                |        |        |        |        |   4.17 ± 0.31 μs   |
| cdf_ad_safe Skellam/Mooncake forward                             |        |        |        |        | 0.103 ± 0.0024 ms  |
| pdf_ad_safe Gamma/Enzyme reverse                                 |        |        |        |        |  0.402 ± 0.005 μs  |
| cdf_ad_safe Weibull/ReverseDiff (compiled)                       |        |        |        |        |   6.3 ± 0.68 μs    |
| cdf_ad_safe Weibull/ReverseDiff (tape)                           |        |        |        |        |   6.52 ± 0.59 μs   |
| logcdf GeneralizedGamma/ForwardDiff                              |        |        |        |        |  2.38 ± 0.038 μs   |
| logsumexp_stream geometric/ReverseDiff (tape)                    |        |        |        |        |  0.083 ± 0.017 ms  |
| nondifferentiable array argument/Enzyme reverse                  |        |        |        |        |  0.056 ± 0.002 μs  |
| pdf_ad_safe Beta/Enzyme forward                                  |        |        |        |        |   5.1 ± 0.27 μs    |
| primal_distribution truncated window/Mooncake reverse            |        |        |        |        |   14.8 ± 0.81 μs   |
| cdf_ad_safe LogNormal/Mooncake forward                           |        |        |        |        |   8.56 ± 0.36 μs   |
| ccdf_ad_safe LogNormal/ForwardDiff                               |        |        |        |        |   0.695 ± 0.2 μs   |
| logcdf_ad_safe Beta/Enzyme forward                               |        |        |        |        |   7.92 ± 0.29 μs   |
| _beta_cdf direct/ReverseDiff (tape)                              |        |        |        |        |  0.97 ± 0.051 μs   |
| _t_cdf direct/Enzyme reverse                                     |        |        |        |        |  0.65 ± 0.006 μs   |
| _skellam_cdf direct (k &lt; 0)/Mooncake forward                  |        |        |        |        |   20.8 ± 0.81 μs   |
| ccdf_ad_safe Gamma/ForwardDiff                                   |        |        |        |        |  1.35 ± 0.026 μs   |
| pdf_ad_safe Beta/Mooncake reverse                                |        |        |        |        |   24.2 ± 3.7 μs    |
| logccdf_ad_safe location-scale TDist/Mooncake reverse            |        |        |        |        |   20.2 ± 1.4 μs    |
| primal_distribution left-truncated window/Enzyme forward         |        |        |        |        |   4.67 ± 0.17 μs   |
| _beta_cdf direct/Enzyme forward                                  |        |        |        |        |   4.95 ± 0.15 μs   |
| fixed_draw pinned realisation/ReverseDiff (tape)                 |        |        |        |        |   0.82 ± 0.12 μs   |
| logccdf_ad_safe Beta/Enzyme reverse                              |        |        |        |        |   3.31 ± 0.13 μs   |
| logcdf GeneralizedGamma/Enzyme reverse                           |        |        |        |        |  3.15 ± 0.014 μs   |
| logccdf_ad_safe Gamma/Mooncake reverse                           |        |        |        |        |   19.4 ± 2.4 μs    |
| cdf_ad_safe TDist/ReverseDiff (tape)                             |        |        |        |        |   15.5 ± 0.78 μs   |
| logccdf_ad_safe Beta/ReverseDiff (compiled)                      |        |        |        |        |   7.91 ± 0.62 μs   |
| logccdf_ad_safe Weibull/Enzyme forward                           |        |        |        |        |   4.61 ± 0.17 μs   |
| logcdf_ad_safe Gamma/Enzyme forward                              |        |        |        |        |  5.87 ± 0.083 μs   |
| ccdf_ad_safe Skellam/Mooncake forward                            |        |        |        |        | 0.103 ± 0.0038 ms  |
| ccdf_ad_safe location-scale TDist/Mooncake reverse               |        |        |        |        |     20 ± 1 μs      |
| logccdf_ad_safe TDist/Enzyme forward                             |        |        |        |        |  6.81 ± 0.086 μs   |
| primal_distribution left-truncated window/ReverseDiff (tape)     |        |        |        |        |   3.26 ± 0.38 μs   |
| _skellam_cdf direct (k &gt;= 0)/ReverseDiff (tape)               |        |        |        |        |   4.56 ± 0.16 μs   |
| primal_distribution left-truncated window/Mooncake reverse       |        |        |        |        |   11.3 ± 0.65 μs   |
| cdf_ad_safe LogNormal/ReverseDiff (compiled)                     |        |        |        |        |   8.46 ± 0.56 μs   |
| logccdf_ad_safe GeneralizedGamma/ReverseDiff (tape)              |        |        |        |        |   12.6 ± 0.59 μs   |
| logcdf GeneralizedGamma/Enzyme forward                           |        |        |        |        |   7.4 ± 0.11 μs    |
| pdf_ad_safe Weibull/Enzyme reverse                               |        |        |        |        |  0.303 ± 0.014 μs  |
| pdf_ad_safe Gamma/Mooncake forward                               |        |        |        |        |    10 ± 0.56 μs    |
| ccdf_ad_safe Beta/Mooncake reverse                               |        |        |        |        |   23.1 ± 3.2 μs    |
| nondifferentiable wrapped term/Mooncake reverse                  |        |        |        |        |   3.95 ± 0.31 μs   |
| ccdf_ad_safe Beta/Enzyme reverse                                 |        |        |        |        |  2.65 ± 0.046 μs   |
| cdf_ad_safe GeneralizedGamma/Enzyme reverse                      |        |        |        |        |  2.38 ± 0.013 μs   |
| cdf_ad_safe Gamma/Mooncake forward                               |        |        |        |        |   8.03 ± 0.51 μs   |
| _gamma_cdf direct/Enzyme reverse                                 |        |        |        |        |  0.304 ± 0.004 μs  |
| logcdf_ad_safe Skellam/ReverseDiff (tape)                        |        |        |        |        |   30.9 ± 1.1 μs    |
| nondifferentiable array argument/ReverseDiff (compiled)          |        |        |        |        |  0.846 ± 0.13 μs   |
| logcdf_ad_safe Beta/Mooncake forward                             |        |        |        |        |   12.8 ± 0.6 μs    |
| logcdf_ad_safe LogNormal/Mooncake forward                        |        |        |        |        |   11.8 ± 0.56 μs   |
| _beta_cdf direct/ForwardDiff                                     |        |        |        |        |  0.793 ± 0.028 μs  |
| fixed_draw pinned realisation/ForwardDiff                        |        |        |        |        |  0.385 ± 0.01 μs   |
| pdf_ad_safe Beta/Mooncake forward                                |        |        |        |        |   11.6 ± 0.63 μs   |
| ccdf_ad_safe Weibull/Mooncake reverse                            |        |        |        |        |   10.2 ± 0.81 μs   |
| pdf_ad_safe Gamma/ForwardDiff                                    |        |        |        |        |  0.696 ± 0.019 μs  |
| pdf_ad_safe GeneralizedGamma/Enzyme reverse                      |        |        |        |        |  1.34 ± 0.043 μs   |
| cdf_ad_safe LogNormal/ForwardDiff                                |        |        |        |        |  0.576 ± 0.012 μs  |
| nondifferentiable captured value/Mooncake reverse                |        |        |        |        |   3.82 ± 0.36 μs   |
| logpdf Gamma at shape 1/Mooncake reverse                         |        |        |        |        |   23.3 ± 3.6 μs    |
| logccdf_ad_safe Skellam/ReverseDiff (compiled)                   |        |        |        |        |   30.8 ± 1.3 μs    |
| logcdf_ad_safe LogNormal/ReverseDiff (tape)                      |        |        |        |        |   11.1 ± 0.72 μs   |
| pdf_ad_safe Weibull/ReverseDiff (tape)                           |        |        |        |        |   17.1 ± 0.97 μs   |
| _skellam_cdf direct (k &lt; 0)/ReverseDiff (tape)                |        |        |        |        |   5.12 ± 0.17 μs   |
| logcdf_ad_safe Beta/ReverseDiff (tape)                           |        |        |        |        |   7.52 ± 0.35 μs   |
| ccdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)             |        |        |        |        |   14.3 ± 1.1 μs    |
| logcdf_ad_safe GeneralizedGamma/Mooncake reverse                 |        |        |        |        |    14 ± 0.85 μs    |
| ccdf_ad_safe Skellam/Mooncake reverse                            |        |        |        |        | 0.0751 ± 0.0057 ms |
| logccdf_ad_safe Beta/Enzyme forward                              |        |        |        |        |   8.02 ± 0.15 μs   |
| logcdf_ad_safe Skellam/ForwardDiff                               |        |        |        |        |   24.5 ± 0.88 μs   |
| pdf_ad_safe LogNormal/Enzyme forward                             |        |        |        |        |   4.63 ± 0.11 μs   |
| ccdf_ad_safe location-scale TDist/Mooncake forward               |        |        |        |        |   21.4 ± 0.82 μs   |
| _gamma_cdf direct/ReverseDiff (tape)                             |        |        |        |        |  0.829 ± 0.048 μs  |
| cdf_ad_safe Beta/ForwardDiff                                     |        |        |        |        |   3.21 ± 0.12 μs   |
| cdf_ad_safe Skellam/ReverseDiff (compiled)                       |        |        |        |        |    30 ± 1.2 μs     |
| logcdf_ad_safe Gamma/ForwardDiff                                 |        |        |        |        |  1.42 ± 0.024 μs   |
| logcdf_ad_safe Gamma/Mooncake forward                            |        |        |        |        |   8.53 ± 0.49 μs   |
| logcdf GeneralizedGamma/Mooncake forward                         |        |        |        |        |    17 ± 0.53 μs    |
| cdf_ad_safe location-scale TDist/Mooncake forward                |        |        |        |        |    21.1 ± 1 μs     |
| logpdf Gamma at shape 1/Enzyme reverse                           |        |        |        |        |  0.311 ± 0.008 μs  |
| pdf_ad_safe Weibull/ReverseDiff (compiled)                       |        |        |        |        |    16.9 ± 1 μs     |
| logccdf_ad_safe LogNormal/Mooncake forward                       |        |        |        |        |   11.8 ± 0.57 μs   |
| primal_distribution truncated window/Mooncake forward            |        |        |        |        |   13.2 ± 0.6 μs    |
| fixed_draw pinned realisation/Enzyme forward                     |        |        |        |        |   4.51 ± 0.08 μs   |
| logcdf_ad_safe Weibull/Mooncake forward                          |        |        |        |        |   8.55 ± 0.46 μs   |
| logpdf Gamma at shape 1/ForwardDiff                              |        |        |        |        |  0.622 ± 0.045 μs  |
| logccdf_ad_safe Skellam/ForwardDiff                              |        |        |        |        |   25.9 ± 0.76 μs   |
| ccdf_ad_safe GeneralizedGamma/ForwardDiff                        |        |        |        |        |  2.36 ± 0.047 μs   |
| ccdf_ad_safe TDist/Enzyme reverse                                |        |        |        |        |  2.24 ± 0.044 μs   |
| logccdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)          |        |        |        |        |   12.6 ± 0.57 μs   |
| logsumexp_stream geometric/Enzyme forward                        |        |        |        |        |   5.53 ± 0.2 μs    |
| pdf_ad_safe Gamma/ReverseDiff (tape)                             |        |        |        |        |    15.3 ± 1 μs     |
| cdf_ad_safe Beta/ReverseDiff (tape)                              |        |        |        |        |   7.22 ± 0.35 μs   |
| ccdf_ad_safe GeneralizedGamma/Enzyme reverse                     |        |        |        |        |  2.38 ± 0.014 μs   |
| pdf_ad_safe LogNormal/Mooncake forward                           |        |        |        |        |   8.53 ± 0.41 μs   |
| logcdf_ad_safe Beta/Mooncake reverse                             |        |        |        |        |   22.7 ± 3.2 μs    |
| pdf_ad_safe Weibull/Enzyme forward                               |        |        |        |        |   4.63 ± 0.24 μs   |
| cdf_ad_safe TDist/Enzyme reverse                                 |        |        |        |        |   2.26 ± 0.17 μs   |
| logcdf_ad_safe Weibull/ReverseDiff (tape)                        |        |        |        |        |   5.63 ± 0.43 μs   |
| cdf_ad_safe Beta/Enzyme forward                                  |        |        |        |        |  7.21 ± 0.082 μs   |
| cdf_ad_safe TDist/Mooncake reverse                               |        |        |        |        |   19.9 ± 3.7 μs    |
| ccdf_ad_safe TDist/ReverseDiff (compiled)                        |        |        |        |        |   15.4 ± 0.8 μs    |
| logcdf_ad_safe location-scale TDist/ReverseDiff (tape)           |        |        |        |        |   25.5 ± 1.1 μs    |
| ccdf_ad_safe LogNormal/Enzyme reverse                            |        |        |        |        |  0.29 ± 0.004 μs   |
| logccdf_ad_safe TDist/ReverseDiff (compiled)                     |        |        |        |        |    15.3 ± 1 μs     |
| logccdf_ad_safe LogNormal/ReverseDiff (compiled)                 |        |        |        |        |   9.41 ± 0.76 μs   |
| logccdf_ad_safe Beta/Mooncake forward                            |        |        |        |        |    13 ± 0.62 μs    |
| ccdf_ad_safe Beta/ForwardDiff                                    |        |        |        |        |   3.19 ± 0.12 μs   |
| cdf_ad_safe TDist/Mooncake forward                               |        |        |        |        |   11.6 ± 0.57 μs   |
| logccdf_ad_safe location-scale TDist/ReverseDiff (compiled)      |        |        |        |        |   25.6 ± 1.6 μs    |
| nondifferentiable wrapped term/Mooncake forward                  |        |        |        |        |   4.17 ± 0.26 μs   |
| logccdf_ad_safe Weibull/ReverseDiff (compiled)                   |        |        |        |        |   5.43 ± 0.56 μs   |
| _skellam_cdf direct (k &gt;= 0)/Enzyme forward                   |        |        |        |        |   8.82 ± 0.27 μs   |
| _t_cdf direct/Enzyme forward                                     |        |        |        |        |   5.13 ± 0.18 μs   |
| logcdf_ad_safe Weibull/Mooncake reverse                          |        |        |        |        |    22 ± 3.2 μs     |
| primal_distribution truncated window/ReverseDiff (tape)          |        |        |        |        |   3.74 ± 0.46 μs   |
| nondifferentiable array argument/Enzyme forward                  |        |        |        |        |  4.55 ± 0.075 μs   |
| ad_eltype seeds a differentiable buffer/ForwardDiff              |        |        |        |        |  0.389 ± 0.021 μs  |
| cdf_ad_safe Skellam/ReverseDiff (tape)                           |        |        |        |        |     30 ± 1 μs      |
| logcdf_ad_safe location-scale TDist/Enzyme reverse               |        |        |        |        |   3.13 ± 0.19 μs   |
| _t_cdf direct/Mooncake reverse                                   |        |        |        |        |   6.67 ± 0.35 μs   |
| cdf_ad_safe Weibull/Mooncake reverse                             |        |        |        |        |   9.89 ± 0.75 μs   |
| logccdf_ad_safe GeneralizedGamma/Enzyme forward                  |        |        |        |        |   6.6 ± 0.29 μs    |
| logpdf Gamma at shape 1/Mooncake forward                         |        |        |        |        |   9.7 ± 0.66 μs    |
| nondifferentiable wrapped term/Enzyme reverse                    |        |        |        |        |  0.045 ± 0.003 μs  |
| logcdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)           |        |        |        |        |   13.3 ± 0.75 μs   |
| cdf_ad_safe LogNormal/Enzyme forward                             |        |        |        |        |   4.48 ± 0.2 μs    |
| logcdf_ad_safe location-scale TDist/Enzyme forward               |        |        |        |        |  7.59 ± 0.099 μs   |
| logccdf_ad_safe LogNormal/ForwardDiff                            |        |        |        |        |  0.638 ± 0.011 μs  |
| logsumexp_stream geometric/Mooncake forward                      |        |        |        |        |   8.37 ± 0.4 μs    |
| pdf_ad_safe Weibull/ForwardDiff                                  |        |        |        |        |  0.604 ± 0.01 μs   |
| ccdf_ad_safe location-scale TDist/ReverseDiff (tape)             |        |        |        |        |   26.4 ± 1.4 μs    |
| cdf_ad_safe location-scale TDist/Mooncake reverse                |        |        |        |        |   19.8 ± 1.6 μs    |
| cdf_ad_safe TDist/Enzyme forward                                 |        |        |        |        |   6.25 ± 0.22 μs   |
| logccdf_ad_safe Gamma/ForwardDiff                                |        |        |        |        |  1.46 ± 0.053 μs   |
| logcdf_ad_safe TDist/Enzyme forward                              |        |        |        |        |   6.75 ± 0.16 μs   |
| ccdf_ad_safe GeneralizedGamma/Mooncake forward                   |        |        |        |        |   16.3 ± 0.97 μs   |
| logcdf_ad_safe Beta/ReverseDiff (compiled)                       |        |        |        |        |   7.29 ± 0.42 μs   |
| logcdf_ad_safe GeneralizedGamma/ForwardDiff                      |        |        |        |        |  2.37 ± 0.041 μs   |
| _gamma_cdf direct/ReverseDiff (compiled)                         |        |        |        |        |  0.833 ± 0.047 μs  |
| logcdf_ad_safe Weibull/Enzyme reverse                            |        |        |        |        |  0.257 ± 0.003 μs  |
| _gamma_cdf direct/ForwardDiff                                    |        |        |        |        |  0.647 ± 0.016 μs  |
| _skellam_cdf direct (k &lt; 0)/Enzyme forward                    |        |        |        |        |   9.22 ± 0.3 μs    |
| logccdf_ad_safe LogNormal/Enzyme reverse                         |        |        |        |        |  0.358 ± 0.004 μs  |
| ccdf_ad_safe Gamma/ReverseDiff (tape)                            |        |        |        |        |   6.24 ± 0.39 μs   |
| nondifferentiable captured value/ReverseDiff (compiled)          |        |        |        |        |   1.14 ± 0.16 μs   |
| logcdf_ad_safe GeneralizedGamma/ReverseDiff (tape)               |        |        |        |        |   13.2 ± 0.81 μs   |
| ccdf_ad_safe Gamma/Mooncake reverse                              |        |        |        |        |   18.8 ± 2.8 μs    |
| _skellam_cdf direct (k &gt;= 0)/ReverseDiff (compiled)           |        |        |        |        |   4.75 ± 0.09 μs   |
| logccdf_ad_safe GeneralizedGamma/Mooncake forward                |        |        |        |        |   17.1 ± 0.69 μs   |
| ccdf_ad_safe Weibull/Mooncake forward                            |        |        |        |        |   9.18 ± 0.58 μs   |
| pdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                  |        |        |        |        |   27.7 ± 1.8 μs    |
| logccdf_ad_safe TDist/Mooncake reverse                           |        |        |        |        |   21.8 ± 4.2 μs    |
| logccdf_ad_safe GeneralizedGamma/Enzyme reverse                  |        |        |        |        |   2.5 ± 0.012 μs   |
| logccdf_ad_safe TDist/Mooncake forward                           |        |        |        |        |   13.2 ± 0.68 μs   |
| ccdf_ad_safe LogNormal/Mooncake reverse                          |        |        |        |        |    18.3 ± 4 μs     |
| ccdf_ad_safe TDist/Mooncake reverse                              |        |        |        |        |   19.6 ± 3.9 μs    |
| _beta_cdf direct/ReverseDiff (compiled)                          |        |        |        |        |  0.935 ± 0.047 μs  |
| logcdf_ad_safe Skellam/Enzyme reverse                            |        |        |        |        | 0.0468 ± 0.0015 ms |
| nondifferentiable wrapped term/Enzyme forward                    |        |        |        |        |   4.48 ± 0.17 μs   |
| logcdf_ad_safe Skellam/Mooncake forward                          |        |        |        |        | 0.103 ± 0.0039 ms  |
| pdf_ad_safe Weibull/Mooncake forward                             |        |        |        |        |   9.42 ± 0.55 μs   |
| primal_distribution truncated window/Enzyme reverse              |        |        |        |        |  0.243 ± 0.008 μs  |
| cdf_ad_safe Weibull/Mooncake forward                             |        |        |        |        |   9.24 ± 0.58 μs   |
| nondifferentiable captured value/Enzyme forward                  |        |        |        |        |  4.52 ± 0.071 μs   |
| cdf_ad_safe location-scale TDist/ReverseDiff (tape)              |        |        |        |        |   25.3 ± 1.4 μs    |
| cdf_ad_safe GeneralizedGamma/ForwardDiff                         |        |        |        |        |  2.33 ± 0.091 μs   |
| ad_eltype seeds a differentiable buffer/ReverseDiff (tape)       |        |        |        |        |   5.22 ± 0.46 μs   |
| ccdf_ad_safe LogNormal/Enzyme forward                            |        |        |        |        |   4.71 ± 0.07 μs   |
| logccdf_ad_safe TDist/ForwardDiff                                |        |        |        |        |   2.5 ± 0.097 μs   |
| logcdf GeneralizedGamma/Mooncake reverse                         |        |        |        |        |   14.1 ± 0.7 μs    |
| logcdf_ad_safe Skellam/Enzyme forward                            |        |        |        |        | 0.0516 ± 0.0016 ms |
| logsumexp_stream geometric/Enzyme reverse                        |        |        |        |        |   1.85 ± 0.06 μs   |
| fixed_draw pinned realisation/ReverseDiff (compiled)             |        |        |        |        |  0.82 ± 0.083 μs   |
| ccdf_ad_safe TDist/Mooncake forward                              |        |        |        |        |   11.5 ± 0.45 μs   |
| cdf_ad_safe location-scale TDist/Enzyme reverse                  |        |        |        |        |   2.46 ± 0.11 μs   |
| logccdf_ad_safe Gamma/Enzyme reverse                             |        |        |        |        |  1.17 ± 0.009 μs   |
| cdf_ad_safe Skellam/Enzyme reverse                               |        |        |        |        |   24.7 ± 1.5 μs    |
| ad_eltype seeds a differentiable buffer/Mooncake reverse         |        |        |        |        |   5.11 ± 0.5 μs    |
| _beta_cdf direct/Enzyme reverse                                  |        |        |        |        |  0.437 ± 0.009 μs  |
| nondifferentiable captured value/Enzyme reverse                  |        |        |        |        |  0.048 ± 0.003 μs  |
| ccdf_ad_safe Skellam/ForwardDiff                                 |        |        |        |        |   25.2 ± 0.92 μs   |
| logcdf_ad_safe LogNormal/ForwardDiff                             |        |        |        |        |  0.584 ± 0.019 μs  |
| ccdf_ad_safe LogNormal/ReverseDiff (tape)                        |        |        |        |        |   8.24 ± 0.55 μs   |
| cdf_ad_safe Beta/Mooncake forward                                |        |        |        |        |   12.3 ± 0.61 μs   |
| ad_eltype seeds a differentiable buffer/ReverseDiff (compiled)   |        |        |        |        |   5.19 ± 0.44 μs   |
| ccdf_ad_safe location-scale TDist/ForwardDiff                    |        |        |        |        |   3.06 ± 0.1 μs    |
| logcdf_ad_safe Beta/Enzyme reverse                               |        |        |        |        |  3.33 ± 0.055 μs   |
| _beta_cdf direct/Mooncake reverse                                |        |        |        |        |   4.67 ± 0.34 μs   |
| cdf_ad_safe TDist/ReverseDiff (compiled)                         |        |        |        |        |   15.6 ± 0.7 μs    |
| nondifferentiable array argument/ReverseDiff (tape)              |        |        |        |        |  0.849 ± 0.13 μs   |
| logccdf_ad_safe LogNormal/ReverseDiff (tape)                     |        |        |        |        |   9.43 ± 0.7 μs    |
| pdf_ad_safe Gamma/Enzyme forward                                 |        |        |        |        |  4.85 ± 0.075 μs   |
| primal_distribution left-truncated window/ForwardDiff            |        |        |        |        |  0.605 ± 0.02 μs   |
| logccdf_ad_safe LogNormal/Mooncake reverse                       |        |        |        |        |   13.1 ± 0.88 μs   |
| cdf_ad_safe Beta/Mooncake reverse                                |        |        |        |        |   22.8 ± 3.3 μs    |
| primal_distribution left-truncated window/Enzyme reverse         |        |        |        |        |  0.322 ± 0.014 μs  |
| cdf_ad_safe Weibull/Enzyme forward                               |        |        |        |        |   4.67 ± 0.1 μs    |
| cdf_ad_safe Weibull/ForwardDiff                                  |        |        |        |        |  0.546 ± 0.026 μs  |
| primal_distribution left-truncated window/Mooncake forward       |        |        |        |        |   10.3 ± 0.5 μs    |
| logccdf_ad_safe Skellam/Mooncake forward                         |        |        |        |        | 0.104 ± 0.0014 ms  |
| _gamma_cdf direct/Mooncake forward                               |        |        |        |        |   5.21 ± 0.37 μs   |
| logcdf_ad_safe Weibull/ReverseDiff (compiled)                    |        |        |        |        |   5.42 ± 0.42 μs   |
| cdf_ad_safe Gamma/Enzyme forward                                 |        |        |        |        |   5.54 ± 0.2 μs    |
| ccdf_ad_safe Weibull/Enzyme forward                              |        |        |        |        |   4.63 ± 0.17 μs   |
| logccdf_ad_safe Beta/Mooncake reverse                            |        |        |        |        |   22.7 ± 2.8 μs    |
| _skellam_cdf direct (k &gt;= 0)/Enzyme reverse                   |        |        |        |        |   4.13 ± 0.15 μs   |
| logcdf_ad_safe LogNormal/Enzyme forward                          |        |        |        |        |  4.68 ± 0.095 μs   |
| fixed_draw pinned realisation/Mooncake reverse                   |        |        |        |        |   3.86 ± 0.37 μs   |
| _t_cdf direct/ReverseDiff (compiled)                             |        |        |        |        |   3.17 ± 0.27 μs   |
| logccdf_ad_safe TDist/ReverseDiff (tape)                         |        |        |        |        |   15.4 ± 0.82 μs   |
| pdf_ad_safe LogNormal/ForwardDiff                                |        |        |        |        |  0.546 ± 0.009 μs  |
| logpdf Gamma at shape 1/ReverseDiff (tape)                       |        |        |        |        |    14.5 ± 1 μs     |
| primal_distribution truncated window/ForwardDiff                 |        |        |        |        |  0.597 ± 0.021 μs  |
| primal_distribution truncated window/ReverseDiff (compiled)      |        |        |        |        |   3.74 ± 0.46 μs   |
| pdf_ad_safe GeneralizedGamma/ReverseDiff (compiled)              |        |        |        |        |    28 ± 1.9 μs     |
| ccdf_ad_safe TDist/ForwardDiff                                   |        |        |        |        |  2.41 ± 0.041 μs   |
| cdf_ad_safe Gamma/ReverseDiff (compiled)                         |        |        |        |        |   4.56 ± 0.42 μs   |
| _skellam_cdf direct (k &gt;= 0)/ForwardDiff                      |        |        |        |        |   4.55 ± 0.16 μs   |
| logcdf_ad_safe Gamma/Enzyme reverse                              |        |        |        |        |  1.33 ± 0.009 μs   |
| ccdf_ad_safe location-scale TDist/Enzyme reverse                 |        |        |        |        |   2.44 ± 0.11 μs   |
| ccdf_ad_safe Weibull/ReverseDiff (compiled)                      |        |        |        |        |   6.01 ± 0.53 μs   |
| cdf_ad_safe GeneralizedGamma/Enzyme forward                      |        |        |        |        |   6.55 ± 0.24 μs   |
| logcdf_ad_safe GeneralizedGamma/Enzyme reverse                   |        |        |        |        |   3.06 ± 0.1 μs    |
| ccdf_ad_safe Skellam/ReverseDiff (compiled)                      |        |        |        |        |   30.1 ± 1.6 μs    |
| nondifferentiable captured value/ReverseDiff (tape)              |        |        |        |        |   1.17 ± 0.18 μs   |
| ccdf_ad_safe TDist/Enzyme forward                                |        |        |        |        |   6.23 ± 0.23 μs   |
| ccdf_ad_safe location-scale TDist/Enzyme forward                 |        |        |        |        |   6.9 ± 0.095 μs   |
| nondifferentiable array argument/ForwardDiff                     |        |        |        |        |  0.362 ± 0.082 μs  |
| logcdf_ad_safe TDist/ForwardDiff                                 |        |        |        |        |  2.37 ± 0.077 μs   |
| cdf_ad_safe location-scale TDist/Enzyme forward                  |        |        |        |        |   6.73 ± 0.3 μs    |
| logcdf_ad_safe location-scale TDist/Mooncake reverse             |        |        |        |        |   19.9 ± 1.2 μs    |
| logpdf Gamma at shape 1/ReverseDiff (compiled)                   |        |        |        |        |    14.3 ± 1 μs     |
| _skellam_cdf direct (k &lt; 0)/ForwardDiff                       |        |        |        |        |   4.92 ± 0.19 μs   |
| ccdf_ad_safe Beta/ReverseDiff (tape)                             |        |        |        |        |   9.15 ± 0.41 μs   |
| logcdf_ad_safe Beta/ForwardDiff                                  |        |        |        |        |   3.26 ± 0.17 μs   |
| ccdf_ad_safe Weibull/ForwardDiff                                 |        |        |        |        |  0.531 ± 0.022 μs  |
| pdf_ad_safe LogNormal/Enzyme reverse                             |        |        |        |        |  0.202 ± 0.003 μs  |
| cdf_ad_safe GeneralizedGamma/ReverseDiff (tape)                  |        |        |        |        |   12.4 ± 0.82 μs   |
| cdf_ad_safe LogNormal/Enzyme reverse                             |        |        |        |        |  0.285 ± 0.007 μs  |
| logccdf_ad_safe Weibull/ForwardDiff                              |        |        |        |        |  0.505 ± 0.024 μs  |
| logccdf_ad_safe location-scale TDist/Enzyme reverse              |        |        |        |        |   3.03 ± 0.14 μs   |
| logccdf_ad_safe Beta/ForwardDiff                                 |        |        |        |        |  3.28 ± 0.038 μs   |

### Memory

| Benchmark                                                        | v0.2.3 | v0.2.2 | v0.2.1 | v0.2.0 |     288e181ddb874c...     |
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

| Benchmark    |     v0.2.3      |      v0.2.2      |      v0.2.1      |      v0.2.0      | 288e181ddb874c... |
|:------------ |:---------------:|:----------------:|:----------------:|:----------------:|:-----------------:|
| time_to_load | 0.34 ± 0.0055 s | 0.338 ± 0.0051 s | 0.338 ± 0.0023 s | 0.338 ± 0.0012 s | 0.339 ± 0.0041 s  |

### Memory

| Benchmark    |        v0.2.3         |        v0.2.2         |        v0.2.1         |        v0.2.0         |   288e181ddb874c...   |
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
