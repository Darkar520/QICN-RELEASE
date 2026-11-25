# I_diff · Measurement Specification v1

A unit is one independently initialized, matched pair of distinct
preregistered preparations receiving the specified common control
history. Freeze the designated null set $N$ as a nonempty finite union
of closed boxes in the normalized readout chart. Each arm is measured
from time zero to the declared horizon. For histories $a,b$ compute
\[
 \min\left(d_T(a,b),\
           \min\{\max_t d(a_t,N),\max_t d(b_t,N)\}\right).
\]
This dimensionless `I_diff` score requires both observed separation
and exit from the null set on each chosen history. $d_T$ is maximum
chart discrepancy over aligned times. With fixed sets and alignments,
the sensitivity is at most twice the instrument bound. Both the
finite-panel statistic and simultaneous population interval use the
[shared contract](RUNTIME_BINDING_GAP.md).

A collapsed pair with identical readout histories, or an arm whose
entire observed window lies in $N$, gives zero. A score whose upper
bound lies at or below the frozen floor defeats that operational witness.
Use independent preparation IDs, matched commands and sensor treatments
to separate the preparation contrast from differences in exposure.
One temporal exit is a negative test for persistence in the specified
null neighborhood on that window. Asymptotic attraction is a different
claim. The owner's anchors are BaseCore `def:idiff` and Paper V
`def:idiff`, including the native support's constructive exit
argument in `thm:infinite-six-predicate-witness`.
