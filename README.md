# Germline SV and CNV calling — workflow architecture

A Snakemake workflow that runs several structural-variant callers over a cohort and
translates their output into one comparable schema. This repository publishes the
**architecture**: the rule graph, the interfaces between layers, the resource model and
the reasoning. The implementations are omitted — see [What is not here](#what-is-not-here).

It is drawn from production work at a university hospital. The components shown are the
ones I built and own; the surrounding study is unpublished, and nothing specific to it
appears here.

---

## The problem this shape solves

Four callers, each with its own idea of what a variant is, run over the same cohort.
Someone has to review the result. The difficulty is not running the tools — it is that
their answers are not comparable until something makes them so, and that a cohort-scale
run has to stay debuggable when one shard of one sample fails at three in the morning.

The workflow is four layers, each one existing so the layer above it can stay simple:

| Layer | Owns | Does not know |
|---|---|---|
| `Snakefile` | what to build | how anything is run |
| `rules/` | when to run it, on what, with which resources | how a command line is formed |
| `wrapper/` | how to invoke one tool, in one pinned environment | which samples exist |
| `standardize/` | how to make callers comparable | how they were run |

A rule never builds a command line; a wrapper never decides which samples it runs on.
That separation is what lets a fifth caller be added without touching the four already
there, and it is why the wrapper directories are self-contained — each carries its own
`environment.yaml`, so two callers can need incompatible versions of the same library and
both still run.

## The gCNV path

GATK's germline CNV caller learns from a group of samples what the read depth of a normal
genome looks like, then reports where a sample departs from it. What it learns only fits
samples sequenced the same way, so every cohort trains its own model. That single fact
sets the shape of eleven rules:

```
preparation (once per reference)
  intervals ──► counts ──► filter ──► shards
                   │          │
                   │          └──► priors
                   ▼
training (cohort mode, on the training samples)
  ploidy ──► train (one job per shard) ──► postprocess ──► calls of a training sample
                   │
                   ▼  the model
calling (case mode, every other sample)
  case_ploidy ──► case_call (one job per sample × shard) ──► case_postprocess
                                                                   │
                                                                   ▼
                                                      cnv ──► merge ──► standardize
```

Three design decisions are worth the interview question:

**Who trains, and who is called, is decided once.** `get_gcnv_training_samples()` and
`get_gcnv_model_dir()` in [`rules/meta.smk`](rules/meta.smk) resolve it before any rule
runs. If a rule worked this out for itself, it would have to agree with every other rule
that did the same, and a disagreement would not fail — it would quietly call some samples
against a model they did not belong to. The sample sheet's `gcnv_train` column lets a
sample be excluded from defining "normal" while still being called.

**Sharding is a checkpoint, not a parameter.** How many shards there are is not known
until the intervals have been filtered, which depends on the training samples' coverage.
Snakemake's `checkpoint` is what lets the rule graph expand after that is known, rather
than forcing a guess up front.

**Case mode reuses the model rather than re-deriving it.** A sample sequenced six months
later is called against the cohort's model, so it stays comparable with it. `model_dir`
in the config points at an earlier run's model, and the case-mode rules are written not
to care which of the two it was.

The resource requests in the rules are deliberate and deliberately not portable:
`gcnv_train`'s memory scales with bins-per-shard times training samples, and
`gcnv_case_call` is the rule that dominates the job count of a large run. Both have to be
measured for a new cohort rather than carried over. The committed values are the shape of
the request, not a recommendation.

## The PanGenie path

PanGenie genotypes a sample's reads against a pangenome panel without aligning them. It
does not discover variants — it decides which of the panel's known variants a sample
carries. It is in the workflow *next to* a discovery caller, not instead of one, and the
README says so because the limitation is the point: it is strong on what the panel
describes and blind to everything else.

Three rules — index once per panel, genotype per sample, then split the multiallelic
bubbles into biallelic records. The split is a script rather than a `bcftools` one-liner
because the genotype has to survive it.

## Standardisation

Each caller describes a variant in its own dialect: its own INFO fields, its own idea of
what an end coordinate means, its own convention for an imprecise breakpoint. The
translation happens once, immediately after calling, before anything else reads the
output. Put it later and every consumer re-implements it, and they drift.

What this layer has to reconcile is more interesting than how it does it, and
[`standardize/std_gcnv.py`](standardize/std_gcnv.py) and
[`std_pangenie.py`](standardize/std_pangenie.py) document it:

- gCNV reports a **copy number**, not a variant type. DEL and DUP are derived by
  comparing it against the sample's ploidy for that contig — which is why the contig
  ploidy calls travel all the way down the workflow.
- gCNV's segment boundaries are **bin edges**. They are exact multiples of the bin length
  and the true breakpoint is somewhere inside the end bins. The schema has to say so
  rather than present a bin edge as a breakpoint.
- PanGenie's coordinates come from **the panel**, not from this sample's reads. The
  schema carries that provenance instead of implying the sample's data placed them.
- A reference call, a no-call and an absent genotype are **three different things** in
  these callers. Collapsing them overstates what was actually checked.

## Layout

```
Snakefile                  what to build
rules/
  meta.smk                 the decisions every rule depends on, made once
  caller/gcnv.smk          11 rules: preparation, training, calling, result
  caller/pangenie.smk      4 rules: index, genotype, biallelic, merge
  standardize.smk          one rule, every caller
wrapper/
  gcnv/<step>/             wrapper.py + meta.yaml + environment.yaml, 9 steps
  pangenie/<step>/         same, 3 steps
standardize/               per-caller translation into the common schema
schema/                    config and sample-sheet validation
config/                    example configuration
```

Each `meta.yaml` is the step's interface contract: what it consumes, what it produces,
and the notes a person needs before changing it. Each `environment.yaml` pins the tool
versions that step was validated against.

## What is not here

Rule bodies, interfaces, resource requests and schemas are complete. These are omitted:

| Omitted | Why |
|---|---|
| Wrapper bodies | The command-line assembly. `raise NotImplementedError` with the contract in the docstring above it. |
| Helper implementations in `rules/meta.smk` | Signatures and contracts only. |
| Cohort sizes, bin lengths, thresholds | Values that encode study decisions. The config carries the **fields**; `config.example.yaml` carries placeholders, not recommendations. |
| The annotation review platform | A Flask application for reviewing calls, built alongside this. Its data model is specific to the study. |
| Downstream classification | A colleague's work, not mine. Not represented here in any form. |
| Any data | No cohort, no samples, no outputs, no paths. |

The omissions are not redaction after the fact. This repository was written to publish a
shape, because the shape is the transferable part: the tools are public, the layering is
the engineering, and the study is not mine alone to describe.

Author: Yu-Yu Lin. Licensed under the MIT License.
