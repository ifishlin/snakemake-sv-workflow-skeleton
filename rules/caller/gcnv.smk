##
# gCNV: GATK's germline copy-number caller.
#
# gCNV learns from a group of samples what the read depth of a normal genome looks
# like, and then reports where a sample has fewer or more copies than that. What it
# learns — the model — only fits samples sequenced the same way, so every cohort
# trains its own model, and a model trained elsewhere can be reused only when the
# sequencing matches.
#
# The steps, in the order of the rules below:
#
#   Preparation (once per reference)
#     gcnv_intervals   cut the reference into bins, annotate them
#     gcnv_counts      count the reads of a sample in every bin
#     gcnv_filter      drop the bins that do not behave in the training samples
#     gcnv_priors      table of the expected number of copies of every contig
#     gcnv_shards      cut the bins into shards, so training runs in parallel
#
#   Training (cohort mode), on the training samples
#     gcnv_ploidy      copies of every contig in every training sample
#     gcnv_train       train the model of one shard
#     gcnv_postprocess put the shards back together: calls of one training sample
#
#   Calling (case mode), on every other sample, against the trained model
#     gcnv_case_ploidy, gcnv_case_call, gcnv_case_postprocess
#
#   Result
#     gcnv_cnv         keep the copy-number changes of a sample
#     gcnv_merge       all samples in one VCF
#
# Two decisions are made up front rather than inside the rules, because every later
# path depends on them: which samples train the model, and how many shards there are.
# The helpers in meta.smk (get_gcnv_training_samples, get_gcnv_case_samples,
# get_gcnv_shards) own that, so a rule never has to ask.
#
# Settings under `gcnv` in the config, all optional — see schema/config.schema.yaml:
#   training_samples  file listing the sample ids to train on
#   training_size     how many samples to pick when no list is given
#   model_dir         a model trained in an earlier run; then nothing is trained here
#   shard_size, bin_length, contigs, min_qs, gatk
#
# Optional column `gcnv_train` of the sample sheet: a sample marked `no` never trains
# the model, it is only called against it.
#
# NOTE: rule bodies are complete; the wrapper implementations they point at are
# skeletons in this repository. See README.md.
GCNV = get_gcnv_config()
GCNV_GATK = GCNV.get("gatk", "gatk")
GCNV_MIN_QS = int(GCNV["min_qs"])
# The directory the trained model is read from. Either this run's training output or a
# model named in the config; get_gcnv_model_dir decides which, once.
GCNV_MODEL = get_gcnv_model_dir()

wildcard_constraints:
    shard=r"shard_\d{4}",


# ---------------------------------------------------------------- preparation


rule gcnv_intervals:
    input:
        reference=reference.genome,
    output:
        intervals="output/gcnv/intervals.interval_list",
        annotated="output/gcnv/intervals.annotated.tsv",
    params:
        bin_length=GCNV["bin_length"],
        contigs=GCNV.get("contigs", []),
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/intervals.log",
    threads: 1
    resources:
        mem_mb=16000,
        runtime=120,
    wrapper:
        "file:wrapper/gcnv/intervals"


rule gcnv_counts:
    input:
        alignment=get_sample_alignment,
        intervals=rules.gcnv_intervals.output.intervals,
    output:
        counts="output/gcnv/counts/{sample}.counts.hdf5",
    params:
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/counts/{sample}.log",
    threads: 1
    resources:
        mem_mb=16000,
        runtime=240,
    wrapper:
        "file:wrapper/gcnv/counts"


rule gcnv_filter:
    input:
        intervals=rules.gcnv_intervals.output.intervals,
        annotated=rules.gcnv_intervals.output.annotated,
        counts=get_gcnv_training_counts,
    output:
        filtered="output/gcnv/intervals.filtered.interval_list",
    params:
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/filter.log",
    threads: 1
    resources:
        mem_mb=32000,
        runtime=240,
    wrapper:
        "file:wrapper/gcnv/filter"


rule gcnv_priors:
    output:
        priors="output/gcnv/contig_ploidy_priors.tsv",
    params:
        contigs=GCNV.get("contigs", []),
    log:
        "logs/gcnv/priors.log",
    threads: 1
    resources:
        mem_mb=2000,
        runtime=10,
    script:
        "../../scripts/gcnv/contig_ploidy_priors.py"


checkpoint gcnv_shards:
    input:
        intervals=rules.gcnv_filter.output.filtered,
    output:
        shards=directory("output/gcnv/shards"),
    params:
        shard_size=GCNV["shard_size"],
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/shards.log",
    threads: 1
    resources:
        mem_mb=8000,
        runtime=60,
    wrapper:
        "file:wrapper/gcnv/shards"


# ------------------------------------------------------------------- training


rule gcnv_ploidy:
    input:
        counts=get_gcnv_training_counts,
        intervals=rules.gcnv_filter.output.filtered,
        priors=rules.gcnv_priors.output.priors,
    output:
        calls=directory("output/gcnv/ploidy-calls"),
        model=directory("output/gcnv/ploidy-model"),
    params:
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/ploidy.log",
    threads: 4
    resources:
        mem_mb=32000,
        runtime=720,
    wrapper:
        "file:wrapper/gcnv/ploidy"


rule gcnv_train:
    input:
        counts=get_gcnv_training_counts,
        intervals="output/gcnv/shards/{shard}.interval_list",
        ploidy=rules.gcnv_ploidy.output.calls,
        annotated=rules.gcnv_intervals.output.annotated,
    output:
        calls=directory("output/gcnv/model/{shard}-calls"),
        model=directory("output/gcnv/model/{shard}-model"),
    params:
        gatk=GCNV_GATK,
        extra=GCNV.get("train_extra", ""),
    log:
        "logs/gcnv/train/{shard}.log",
    threads: 4
    # Memory scales with bins per shard times training samples. Measure it for a new
    # cohort rather than carrying this number over.
    resources:
        mem_mb=64000,
        runtime=2880,
    wrapper:
        "file:wrapper/gcnv/train"


rule gcnv_postprocess:
    input:
        calls=get_gcnv_shard_calls,
        model=get_gcnv_shard_models,
        ploidy=rules.gcnv_ploidy.output.calls,
    output:
        intervals_vcf="output/gcnv/cohort/{sample}.intervals.vcf.gz",
        segments_vcf="output/gcnv/cohort/{sample}.segments.vcf.gz",
        ratios="output/gcnv/cohort/{sample}.denoised.tsv",
    params:
        sample_index=get_gcnv_training_sample_index,
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/postprocess/{sample}.log",
    threads: 1
    resources:
        mem_mb=16000,
        runtime=240,
    wrapper:
        "file:wrapper/gcnv/postprocess"


# -------------------------------------------------------------------- calling


rule gcnv_case_ploidy:
    input:
        counts="output/gcnv/counts/{sample}.counts.hdf5",
        model=f"{GCNV_MODEL}/ploidy-model",
    output:
        calls=directory("output/gcnv/case/{sample}/ploidy-calls"),
    params:
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/case_ploidy/{sample}.log",
    threads: 1
    resources:
        mem_mb=16000,
        runtime=120,
    wrapper:
        "file:wrapper/gcnv/case_ploidy"


rule gcnv_case_call:
    input:
        counts="output/gcnv/counts/{sample}.counts.hdf5",
        model=f"{GCNV_MODEL}/model/{{shard}}-model",
        ploidy=rules.gcnv_case_ploidy.output.calls,
    output:
        calls=directory("output/gcnv/case/{sample}/{shard}-calls"),
    params:
        gatk=GCNV_GATK,
        extra=GCNV.get("case_extra", ""),
    log:
        "logs/gcnv/case_call/{sample}/{shard}.log",
    threads: 2
    # One job per sample per shard: this rule dominates the job count of a large run.
    resources:
        mem_mb=16000,
        runtime=240,
    wrapper:
        "file:wrapper/gcnv/case_call"


rule gcnv_case_postprocess:
    input:
        calls=get_gcnv_case_shard_calls,
        model=get_gcnv_case_shard_models,
        ploidy=rules.gcnv_case_ploidy.output.calls,
    output:
        intervals_vcf="output/gcnv/case/{sample}.intervals.vcf.gz",
        segments_vcf="output/gcnv/case/{sample}.segments.vcf.gz",
        ratios="output/gcnv/case/{sample}.denoised.tsv",
    params:
        sample_index=0,  # case mode writes one sample per run
        gatk=GCNV_GATK,
    log:
        "logs/gcnv/case_postprocess/{sample}.log",
    threads: 1
    resources:
        mem_mb=16000,
        runtime=240,
    wrapper:
        "file:wrapper/gcnv/postprocess"


# --------------------------------------------------------------------- result


rule gcnv_cnv:
    """Keep the records that are an actual copy-number change, above the quality floor.

    A sample's segment VCF contains a record for every segment, reference calls
    included. Everything downstream wants the changes, so the filter happens once,
    here, rather than in each consumer.
    """
    input:
        vcf=get_gcnv_segments,
    output:
        vcf="output/gcnv/cnv/{sample}.cnv.vcf.gz",
    params:
        min_qs=GCNV_MIN_QS,
    log:
        "logs/gcnv/cnv/{sample}.log",
    threads: 1
    resources:
        mem_mb=4000,
        runtime=30,
    script:
        "../../scripts/gcnv/filter_calls.py"


rule gcnv_merge:
    input:
        vcfs=expand("output/gcnv/cnv/{sample}.cnv.vcf.gz", sample=get_all_samples()),
    output:
        vcf="output/gcnv/{project}.gcnv.vcf.gz",
    log:
        "logs/gcnv/merge/{project}.log",
    threads: 4
    resources:
        mem_mb=16000,
        runtime=120,
    script:
        "../../scripts/gcnv/merge.py"
