# A compiled ReverseDiff tape keeps the branches taken where it was recorded.
# A function that picks a tail or a series from its values is called through
# `_replayed`, which the ReverseDiff extension records as one node, so the
# choice is made again on every replay.
_replayed(f::F, args...) where {F} = f(args...)
