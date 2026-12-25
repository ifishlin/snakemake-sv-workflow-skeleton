##
# PanGenie: alignment-free genotyping against a pangenome reference panel.
#
# PanGenie does not discover variants. It takes a panel of variants that are already
# known and phased, and decides which of them a sample carries, straight from the
# reads. That bounds what this caller can contribute: it is good at the variants the
# panel already describes, and blind to everything else. It is in the workflow next to
# a discovery caller for exactly that reason, not instead of one.
#
# The steps:
#   pangenie_index      build the panel index — once per panel, not per sample
#   pangenie_genotype   genotype one sample's reads against the index
#   pangenie_biallelic  split multiallelic bubbles into biallelic records
#   pangenie_merge      all samples in one VCF
#
# Settings under `pangenie` in the config — see schema/config.schema.yaml:
#   panel        the phased, multiallelic panel VCF
#   segments     the panel's segment definitions, needed to split the bubbles
#   threads, extra
PANGENIE = get_pangenie_config()


rule pangenie_index:
    input:
        reference=reference.genome,
        panel=PANGENIE["panel"],
    output:
        index=directory("output/pangenie/index"),
    params:
        extra=PANGENIE.get("index_extra", ""),
    log:
        "logs/pangenie/index.log",
    threads: 8
    resources:
        mem_mb=64000,
        runtime=720,
    wrapper:
        "file:wrapper/pangenie/index"


rule pangenie_genotype:
    input:
        reads=get_sample_reads,
        index=rules.pangenie_index.output.index,
    output:
        vcf="output/pangenie/genotype/{sample}.vcf.gz",
    params:
        extra=PANGENIE.get("extra", ""),
    log:
        "logs/pangenie/genotype/{sample}.log",
    threads: 16
    # Alignment-free, but it holds the panel's k-mer index in memory: the request
    # follows the panel size, not the sample's coverage.
    resources:
        mem_mb=96000,
        runtime=720,
    wrapper:
        "file:wrapper/pangenie/genotype"


rule pangenie_biallelic:
    input:
        vcf=rules.pangenie_genotype.output.vcf,
        segments=PANGENIE["segments"],
    output:
        vcf="output/pangenie/biallelic/{sample}.vcf.gz",
    log:
        "logs/pangenie/biallelic/{sample}.log",
    threads: 1
    resources:
        mem_mb=8000,
        runtime=60,
    wrapper:
        "file:wrapper/pangenie/biallelic"


rule pangenie_merge:
    input:
        vcfs=expand("output/pangenie/biallelic/{sample}.vcf.gz",
                    sample=get_all_samples()),
    output:
        vcf="output/pangenie/{project}.pangenie.vcf.gz",
    log:
        "logs/pangenie/merge/{project}.log",
    threads: 4
    resources:
        mem_mb=16000,
        runtime=120,
    script:
        "../../scripts/pangenie/merge.py"
