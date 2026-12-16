"""Reject Squirrel's exit-zero error output as well as ordinary process failures."""
import re


def accepted_output(returncode, output, expected=None):
    if returncode != 0 or re.search(r"\bFAIL\b|AN ERROR HAS", output):
        return False
    return expected is None or re.search(expected, output) is not None
