# I_id · Measurement Specification v1

The executable `I_id` measures discrimination in a finite, frozen catalogue.
Paper V calls its structural source `I_ri` in `def:iri`. Use the
[shared contract](RUNTIME_BINDING_GAP.md).

One independently initialized block contains fixed-length aligned readout
histories for the reference, a separate same-identity matched preparation,
and every alternative in the frozen catalogue. Identity labels are assigned
by the preparation protocol before scoring. All histories use the same
normalized observable chart and commands. Let $d_T$ be maximum coordinate
discrepancy over aligned observation times. The dimensionless score is
\[
 \max(0,\min_a d_T(r,a)-d_T(r,s)),
\]
where $r$ is the reference, $s$ the matched same-identity history, and $a$
ranges over prespecified alternatives. Each distance has sensitivity at
most twice the instrument bound. The score has sensitivity at most four
times that bound. Outer-block uncertainty follows the shared contract.

The negative control gives an inequivalent preparation the same observed
history as the reference while holding the measurement schedule fixed.
It defeats positive catalogue separation. The decision uses the frozen
positive separation floor and both the finite-panel and expected-block
uncertainty. Matching assumes chart alignment across preparations, fixed
equivalence labels from an independent preparation mechanism, and no
outcome-selected alternatives. Chance agreement in the chosen readout
alone does not identify the underlying object.

The mathematical anchors are BaseCore weighted-history consistency,
Paper V `def:iri` and `thm:addressable-identity-alternatives`.
Identification of a full inverse limit requires all-stage compatibility
and separation from the entire admitted dialogue of alternatives. The
executable catalogue gives evidence only for the alternatives it lists.
