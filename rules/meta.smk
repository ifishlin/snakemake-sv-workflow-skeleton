##
# The decisions every rule depends on, made once.
#
# Which samples train the model, how the genome is sharded, where a sample's reads
# live: a rule that worked these out for itself would have to agree with every other
# rule that did the same. These helpers own those answers so the rules can just ask.
#
# Implementations are omitted in this repository; the signatures and contracts are
# what the rule files are written against. See README.md.
from pathlib import Path


def get_all_samples() -> list[str]:
    """Every sample id in the sample sheet, in sheet order."""
    raise NotImplementedError


def get_sample_alignment(wildcards) -> str:
    """Path to one sample's alignment."""
    raise NotImplementedError


def get_sample_reads(wildcards) -> list[str]:
    """Paths to one sample's read files."""
    raise NotImplementedError


# ----------------------------------------------------------------------- gCNV


def get_gcnv_config() -> dict:
    """The `gcnv` block of the config, validated against the schema."""
    raise NotImplementedError


def get_gcnv_training_samples() -> list[str]:
    """The samples the model is trained on.

    Either the list named in the config, or a pick of `training_size` samples from
    those not excluded by the sample sheet's `gcnv_train` column. Decided once, so
    that two rules can never disagree about who trained the model.
    """
    raise NotImplementedError


def get_gcnv_case_samples() -> list[str]:
    """Every sample that is called against the model rather than training it."""
    raise NotImplementedError


def get_gcnv_training_counts(wildcards) -> list[str]:
    """Read-count files of the training samples."""
    raise NotImplementedError


def get_gcnv_training_sample_index(wildcards) -> int:
    """A training sample's position in the cohort, which is how gCNV addresses it."""
    raise NotImplementedError


def get_gcnv_model_dir() -> str:
    """Where the trained model is read from.

    A model named in the config, or this run's own training output. Resolving it here
    is what lets the case-mode rules be written without knowing which it was.
    """
    raise NotImplementedError


def get_gcnv_shards(wildcards) -> list[str]:
    """Shard ids, from the checkpoint that cut the filtered intervals."""
    raise NotImplementedError


def get_gcnv_shard_calls(wildcards) -> list[str]:
    """Per-shard call directories of the training run."""
    raise NotImplementedError


def get_gcnv_shard_models(wildcards) -> list[str]:
    """Per-shard model directories of the training run."""
    raise NotImplementedError


def get_gcnv_case_shard_calls(wildcards) -> list[str]:
    """Per-shard call directories of one case sample."""
    raise NotImplementedError


def get_gcnv_case_shard_models(wildcards) -> list[str]:
    """Per-shard model directories the case sample was called against."""
    raise NotImplementedError


def get_gcnv_segments(wildcards) -> str:
    """A sample's segment VCF, from training or from case mode as appropriate."""
    raise NotImplementedError


# ------------------------------------------------------------------- PanGenie


def get_pangenie_config() -> dict:
    """The `pangenie` block of the config, validated against the schema."""
    raise NotImplementedError


# -------------------------------------------------------------- standardising


def get_standardize_input(wildcards) -> dict:
    """The VCF to standardise, plus whatever that caller needs alongside it."""
    raise NotImplementedError


def get_standardize_caller_name(wildcards) -> str:
    """The caller name the standardiser expects, which is not always the rule's."""
    raise NotImplementedError


def get_standardize_extra(wildcards) -> str:
    """Caller-specific standardisation arguments."""
    raise NotImplementedError
