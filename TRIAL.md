# Trial: MeasureBase inside EpiAwareADTools

An experiment for EpiAware/ProjectProposals#23.
It is not for merging, and nothing depends on it.
It uses MeasureBase 0.15.0, the registered version.

## What changed

The `Gamma` and `Beta` tails and their derivatives come from MeasureBase's `smf`, `csmf`, `logsmf` and `logcsmf`.
Our own series, and our rules for them on ForwardDiff, Mooncake, Enzyme and ChainRules, are gone.
ReverseDiff has no support in MeasureBase, so each call is one node on its tape, differentiated by ForwardDiff.
`src/measure_tails.jl` holds all of it.
`TDist`, the count laws, truncation, `quantile` and everything else stay as they were.

`src` and `ext` lose 1,409 lines and gain 48.
The 22 test items for the removed functions went too, 684 lines.
Some of those also covered nested derivatives and deep tails, which were checked again by hand for this trial.

## Speed

The best of two runs for each version, over 40 cases: `cdf`, `ccdf`, their logs and `quantile`, at single points and in batches of 21 to 24.

| | Median time against dev | Best | Worst | Cases more than 10% slower |
|:--|--:|--:|--:|--:|
| Value | 1.01 | 0.50 | 3.60 | 17 |
| ForwardDiff | 1.08 | 0.62 | 2.42 | 16 |
| ReverseDiff | 1.33 | 0.69 | 4.42 | 31 |
| ReverseDiff, compiled | 2.00 | 0.71 | 3.72 | 32 |
| Mooncake forward | 0.79 | 0.40 | 1.84 | 10 |
| Mooncake reverse | 1.18 | 0.51 | 2.75 | 21 |
| Enzyme forward | 0.97 | 0.46 | 2.57 | 15 |
| Enzyme reverse | 0.89 | 0.49 | 2.07 | 13 |

One run of the same code can differ from the next by half, so read single cases with care.
The slowest are the `quantile` of a `Beta`, a log tail where the probability is close to one, and everything on ReverseDiff.

A line list of 300 double censored records takes the same time within that noise.
ConvolvedDistributions has its own code for a `Gamma` beside a window, so a model like that hardly touches what changed.

Loading MeasureBase takes about half a second more, after Distributions.jl.

## Accuracy

- **Tails:** 9,600 values from six families, checked with 60 digits. Above 1e-50, MeasureBase has none off by more than 1e-6. Dev has 34, all in a log `cdf` very close to zero or an extreme `Beta`.
- **Counts:** 514 log tails of count laws, checked with 80 digits. The branch has none off by more than 1e-10, and dev has 85.
- **Second derivatives:** of 112 combinations, 33 that throw on dev work here, and none got worse. A two line change to our own Mooncake rules cures 16 of the 33 on dev.

## Tests

The unit tests gave 3,758 passes, 7 failures and 2 errors.
The failures are rounding in the tests' own reference values, and the errors called removed functions, whose tests are now gone.

| Suite | Pass | Fail or error | What fails |
|:--|--:|--:|:--|
| ForwardDiff | 8,192 | 73 | `NaN` at the ends of the support, at an underflowed scale, or a `NaN` point that gives 0 |
| ReverseDiff | 4,084 | 0 | |
| ReverseDiff, compiled | 9,227 | 23 | `NaN` at the ends of the support |
| Mooncake forward | 4,677 | 120 | Slopes of `Beta`, `BetaPrime` and `FDist`, below |
| Mooncake reverse | 7,785 | 75 | 44 `NaN` at the ends of the support, 30 checks that a call has its own rule, 1 `Beta` slope on forward mode |
| Enzyme forward | 4,903 | 0 | |
| Enzyme reverse | 6,576 | 44 | `NaN` at the ends of the support |

The same 44 failures at the ends of the support are in three suites, because one test runs four backends under each.
A few guards of our own would cure the `NaN`s.

**Mooncake forward gives wrong slopes for a `Beta`, with no error.**
The slope in a shape that is exactly 1 comes back as 0.
So do both slopes at 0.5 when the two shapes are equal.
This is MeasureBase alone, without this package:

```julia
using MeasureBase, Distributions, DifferentiationInterface
import Mooncake

f(p) = MeasureBase.smf(Beta(p[1], p[2]), 0.5)
gradient(f, AutoMooncakeForward(; config = nothing), [0.5, 1.0])
# [-0.490, 0.0], where [-0.490, 0.292] is right
```

Over a grid of 1,053 shapes and points, 229 are off by more than 1e-4.
All but 2 are one of those two cases.
`cdf` from Distributions.jl gets all 1,053 right on the same backend, and so does MeasureBase on Mooncake reverse.

## What MeasureBase would need

- The right slopes of a `Beta` on Mooncake forward.
- Support for ReverseDiff.
- One public call for both tails of a law. The log tails work out the incomplete gamma or beta function twice.
- A finite slope in the parameters at an infinite point. It is `NaN` for a `Gamma` on Mooncake and Enzyme reverse.
- The right slope of a `TDist` `cdf` at zero. It is 0 on Mooncake and Enzyme, with no error, where 0.378 is right for 4.5 degrees of freedom.
- Gradients of the count laws, and of a `TDist` in its degrees of freedom, on ForwardDiff.
