##
# Standardisation: make every caller's output answer to the same schema.
#
# Each caller describes a variant in its own dialect — its own INFO fields, its own
# idea of what an end coordinate means, its own conventions for an imprecise
# breakpoint. Anything that compares callers, merges them, or reports them together
# has to speak one dialect, so the translation happens once, here, immediately after
# calling and before anything else reads the output.
#
# Putting it anywhere later means every consumer re-implements it, and they drift.
rule standardize:
    input:
        unpack(get_standardize_input),
    output:
        vcf="output/{project}/{project}.{caller}.gatk.vcf.gz",
    params:
        caller=get_standardize_caller_name,
        reference=reference.genome,
        format="gatk",
        extra=get_standardize_extra,
    log:
        "logs/standardize/{project}.{caller}.log",
    threads: 4
    resources:
        mem_mb=16000,
        runtime=60,
    script:
        "../standardize/standardize.py"
