##
# Germline SV and CNV calling across several callers, standardised into one report.
#
# The workflow is four layers, and each one exists so the layer above it can stay
# simple:
#
#   Snakefile      what to build
#   rules/         when to run it, and with what resources
#   wrapper/       how to invoke one tool, pinned to one environment
#   standardize/   how to make the callers' answers comparable
#
# A rule never builds a command line, and a wrapper never decides which samples it
# runs on. Keeping those apart is what lets a caller be added without touching the
# ones already there.
#
# This repository is a skeleton: the rule graph, the interfaces and the resource
# model are complete; the wrapper bodies and helper implementations are not. See
# README.md.
configfile: "config/config.yaml"


include: "rules/meta.smk"
include: "rules/caller/gcnv.smk"
include: "rules/caller/pangenie.smk"
include: "rules/standardize.smk"


rule all:
    input:
        expand(
            "output/{project}/{project}.{caller}.gatk.vcf.gz",
            project=config["project"],
            caller=config["callers"],
        ),
