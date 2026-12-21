# Whether a function has a method of its own for given argument types, as
# opposed to a catch-all method on an untyped first argument. The answer is
# cached per function type and argument types, and the cache is cleared when
# the world age changes, so a method defined later is seen. The cache is keyed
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

The answer is cached for each function type and argument types. The cache is
cleared when the world age changes, so a method defined after a first call is
seen on the next call. A call that hits the cache does not allocate.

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
function has_own_method(f, types::Type{<:Tuple})
    world = Base.get_world_counter()
    lock(_METHOD_LOCK)
    try
        if _METHOD_WORLD[] != world
            empty!(_METHOD_CACHE)
            _METHOD_WORLD[] = world
        end
        inner = get(_METHOD_CACHE, typeof(f), nothing)
        if inner !== nothing
            cached = get(inner, types, nothing)
            cached === nothing || return cached
        end
        result = _own_method(f, types)
        inner = get!(_METHOD_CACHE, typeof(f)) do
            IdDict{Type, Bool}()
        end
        inner[types] = result
        return result
    finally
        unlock(_METHOD_LOCK)
    end
end

function _own_method(f, types::Type{<:Tuple})
    hasmethod(f, types) || return false
    arg = Base.unwrap_unionall(which(f, types).sig).parameters[2]
    arg isa TypeVar && (arg = arg.ub)
    return arg !== Any
end
