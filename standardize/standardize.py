"""Translate one caller's VCF into the common schema.

Dispatches on the caller name to the module that knows that caller's dialect. Adding
a caller means adding a module here, not editing the ones already present.

Implementation omitted; see README.md.
"""
__author__ = "Yu-Yu Lin"

from . import std_gcnv, std_pangenie

STANDARDISERS = {
    "gcnv": std_gcnv.standardize,
    "pangenie": std_pangenie.standardize,
}


def main(snakemake) -> None:
    """Read `input.vcf`, write `output.vcf` in the common schema."""
    raise NotImplementedError


if __name__ == "__main__":  # pragma: no cover - Snakemake injects `snakemake`
    main(snakemake)  # noqa: F821
