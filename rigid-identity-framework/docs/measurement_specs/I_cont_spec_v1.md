# I_cont · Measurement Specification v1

One independently initialized block contains trajectories for the frozen
continuity trial IDs. Freeze the chart, horizon, admissible intervention
domain, maximum step size $b$, and compatibility relation independently
of outcomes. The primitive time unit is one sampled observation interval.
The executable `I_cont` score measures residual clearance in the fixed
normalized chart, $\max(0,b-\max_{t,\mathrm{trial}}d(x_{t+1},x_t))$.
Its sensitivity is at most twice the deterministic instrument error
bound with fixed categorical labels. Alignment and resampling beyond
the frozen observation schedule require a different protocol version.

A trajectory marked both identity-preserved and incompatible sets
the score to zero and triggers a categorical veto. Those classifications
must be established independently of the scalar step bound, using the
frozen matching and regime rule. The library receives the categorical
labels as typed records. It cannot validate the expert regime map or
make an uncertain classification definite. Any unresolved classification
requires the caller to withhold the witness. Perturbation and sham arms
assume common preparation and timing, matched sensor uncertainty, and
control assignment recorded before scoring.

The negative control injects a regime-incompatible jump while the
independent matching rule still identifies the same preparation class.
A confirmed jump defeats the finite-panel witness even if the average
step margin is high. The [shared contract](RUNTIME_BINDING_GAP.md) supplies
the uncertainty and numerical decision for the step margin. The anchors
are BaseCore `def:icont`, Paper V `def:icont` and Paper IX
`thm:bridge-bidirectional-small-gain` in its common-prefix fibres.
A sampled rectangular chart gives no continuous-time or topological
guarantee across arbitrary fibres.
