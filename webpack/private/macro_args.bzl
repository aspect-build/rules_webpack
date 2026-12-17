"""Helpers for arguments that may come from a symbolic macro."""

def require_plain(value, param, macro):
    """Fail with guidance when `value` is a `select` that `macro` would have to read.

    An attribute of a symbolic macro that is not declared `configurable = False` arrives
    wrapped in a `select`. Such a value can only be forwarded to a rule, so the macros call
    this helper for the arguments they read to derive targets, labels and command lines.

    Args:
        value: the argument passed to the macro
        param: name of the argument, for the message
        macro: name of the macro, for the message
    """
    if type(value) == "select":
        fail("{}: `{}` must not be configurable. In a symbolic macro, declare the attribute that passes it with `configurable = False`.".format(macro, param))
