"""Helpers for arguments that may come from a symbolic macro."""

def require_plain(value, param, macro):
    """Fail with guidance when `value` is a `select` that `macro` would have to read.

    A `select` can only be forwarded to a rule, so the macros call this helper for the
    arguments they read to derive targets, labels and command lines. Besides a `select` in a
    BUILD file, this catches an attribute of a symbolic macro that is not declared
    `configurable = False`, which arrives wrapped in a `select`.

    Args:
        value: the argument passed to the macro
        param: name of the argument, for the message
        macro: name of the macro, for the message
    """
    if type(value) == "select":
        fail("{}: `{}` cannot be a `select()`. If it comes from a symbolic macro, declare the attribute with `configurable = False`.".format(macro, param))
