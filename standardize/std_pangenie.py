"""PanGenie's dialect, translated into the common schema.

What has to be reconciled:

* Its coordinates come from the panel, not from this sample's reads. A breakpoint is
  as precise as the panel made it, and the schema should carry that provenance rather
  than imply the sample's data placed it.
* After the bubbles are split, several biallelic records can describe one panel
  event. They have to stay traceable to it, or a later merge will count one event
  several times.
* An absent genotype means the panel had nothing to say there. That is not a
  reference call, and flattening it into one would overstate what was checked.

Implementation omitted; see README.md.
"""
__author__ = "Yu-Yu Lin"


def standardize(record, *, panel_id: str):
    """Return one record in the common schema, or None to drop it."""
    raise NotImplementedError
