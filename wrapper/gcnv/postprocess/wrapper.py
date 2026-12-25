"""gCNV/PanGenie wrapper skeleton — gatk PostprocessGermlineCNVCalls.

Snakemake calls this file with a `snakemake` object in scope. The real wrapper reads
the fields below off it, assembles the command line and hands it to `shell`.

Reads:
    input.calls
    input.model
    input.ploidy
    output.intervals_vcf
    output.segments_vcf
    output.ratios
    params.sample_index
    params.gatk

The body is omitted in this repository. See README.md § What is not here.
"""
__author__ = "Yu-Yu Lin"


def main(snakemake) -> None:
    """Assemble and run the gatk PostprocessGermlineCNVCalls command for this step.

    The real implementation:
      1. reads the inputs, outputs and params listed in the module docstring
      2. checks the output names agree with what the tool will write
      3. builds the command line, including the caller-specific `extra`
      4. runs it under `shell` with the rule's log redirected
    """
    raise NotImplementedError(
        "Implementation omitted. This repository publishes the workflow architecture; "
        "see README.md."
    )


if __name__ == "__main__":  # pragma: no cover - Snakemake injects `snakemake`
    main(snakemake)  # noqa: F821
