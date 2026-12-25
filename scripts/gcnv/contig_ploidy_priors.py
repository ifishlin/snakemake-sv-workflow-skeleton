"""Workflow script: contig_ploidy_priors.

Called by a rule through Snakemake's `script:` directive, so it reads its inputs,
outputs and params off the `snakemake` object in scope.

Implementation omitted; see README.md.
"""
__author__ = "Yu-Yu Lin"


def main(snakemake) -> None:
    raise NotImplementedError


if __name__ == "__main__":  # pragma: no cover - Snakemake injects `snakemake`
    main(snakemake)  # noqa: F821
