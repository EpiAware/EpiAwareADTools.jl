# Whether a function has a method of its own for given argument types, as
# opposed to a catch-all method on an untyped first argument. The answer is
# cached per function type and argument types. It is decided in the world of
# the calling task, because that is the world in which the caller's own call
# resolves, and the cache is cleared when that world changes. The cache is keyed
# by identity at two levels, because hashing a tuple of types allocates and a
# read of the cache must not.

const _METHOD_LOCK = ReentrantLock()
const _METHOD_CACHE = IdDict{DataType, IdDict{Type, Bool}}()
const _METHOD_WORLD = Ref{UInt}(0)

@doc raw"""
    has_own_method(f, types)

Whether `f` has a method for the argument types `types` whose first argument
has a declared type.

# Arguments
- `f`: the function.
- `types`: the argument types, as a tuple type, as for `hasmethod`.

# Returns
It returns `false` when there is no
method, and when the method that applies takes an untyped first argument, such
as `Statistics.quantile(itr, p)` or `Statistics.mean(itr)`. It returns `true`
when the first argument has a declared type, even a wide one such as
`AbstractVector`.

The answer is decided in the world age of the calling task, because that is
the world in which the caller's own call resolves. A method defined after a
first call is seen on the next call from a later world, and not from an older
one. The answer is cached for each function type and argument types, and the
cache is cleared when the world age changes.

Pass a type that inference knows, such as `Tuple{typeof(x)}` built at the call
site, and not a `DataType` held in a variable. Then the call is specialised and
a call that hits the cache does not allocate.

# Examples
```jldoctest
julia> using EpiAwareADTools: has_own_method

julia> using Distributions: Normal, quantile

julia> has_own_method(quantile, Tuple{Normal{Float64}, Float64})
true

julia> struct Duck end

julia> has_own_method(quantile, Tuple{Duck, Float64})
false
```
"""
function has_own_method(f::F, ::Type{S}) where {F, S <: Tuple}
    world = Base.tls_world_age()
    lock(_METHOD_LOCK)
    try
        if _METHOD_WORLD[] != world
            empty!(_METHOD_CACHE)
            _METHOD_WORLD[] = world
        end
        inner = get(_METHOD_CACHE, F, nothing)
        if inner !== nothing
            cached = get(inner, S, nothing)
            cached === nothing || return cached
        end
        result = _own_method(f, S, world)
        inner = get!(_METHOD_CACHE, F) do
            IdDict{Type, Bool}()
        end
        inner[S] = result
        return result
    finally
        unlock(_METHOD_LOCK)
    end
end

# `which` has no world argument, so this calls `Base._which` as `which` does.
function _own_method(f, ::Type{S}, world::UInt) where {S <: Tuple}
    hasmethod(f, S; world) || return false
    sig = Base.signature_type(f, S)
    method = Base._which(sig; world, raise = false)
    method === nothing && return false
    arg = Base.unwrap_unionall(method.method.sig).parameters[2]
    arg isa TypeVar && (arg = arg.ub)
    return arg !== Any
end
