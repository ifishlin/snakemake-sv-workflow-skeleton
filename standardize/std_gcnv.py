"""gCNV's dialect, translated into the common schema.

What has to be reconciled:

* gCNV reports a copy number, not a variant type. DEL and DUP are derived by
  comparing the called copy number against the sample's ploidy for that contig —
  which is why the contig ploidy calls travel this far down the workflow.
* Its segments are bin boundaries. They are precise in the sense that they are exact
  multiples of the bin length, and imprecise in the sense that the true breakpoint
  lies somewhere inside the end bins. The common schema has to say so rather than
  present a bin edge as a breakpoint.
* A reference call and a no-call are different things in gCNV and must not collapse
  into one here.

Implementation omitted; see README.md.
"""
__author__ = "Yu-Yu Lin"


def standardize(record, *, ploidy, bin_length: int):
    """Return one record in the common schema, or None to drop it."""
    raise NotImplementedError
