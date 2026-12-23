libnauty(::Type{UInt16}) = nauty_jll.libnautyTS
libnauty(::Type{UInt32}) = nauty_jll.libnautyTW
libnauty(::Type{UInt64}) = nauty_jll.libnautyTL

# `@cfunction` pointers go stale when they are serialized into a precompiled image, so these have
# to be created by `__init__` rather than at load time.
const _GENERATOR_CALLBACK = Ref(C_NULL)
const _LEVEL_CALLBACK = Ref(C_NULL)

"""
    NautyOptions

Options that control a run of nauty.
The fields mirror nauty's `optionblk` structure, see the nauty user guide for a description of each field.

!!! warning "Options can change the canonical form"

    The fields `digraph`, `defaultptn`, `tc_level`, `userrefproc`, `invarproc`, `mininvarlevel`, `maxinvarlevel` and `invararg` affect the canonical labeling that nauty computes.
    Canonical forms and the values of [`canonical_id`](@ref) are only comparable between graphs that were processed with the same values of these fields.
    For example, an undirected graph can be processed with `digraph=true` or with `digraph=false`, but the two canonical forms are different in general.
"""
struct NautyOptions
    getcanon::Cint # Warning: setting getcanon to false means that nauty will NOT compute the canonical representative, which may lead to unexpected results.
    digraph::Cbool # This needs to be true if the graph is directed or has loops. Disabling this option for undirected graphs with no loops may increase performance.
    writeautoms::Cbool
    writemarkers::Cbool
    defaultptn::Cbool
    cartesian::Cbool
    linelength::Cint

    outfile::Ptr{Cvoid}
    userrefproc::Ptr{Cvoid}
    userautomproc::Ptr{Cvoid}
    userlevelproc::Ptr{Cvoid}
    usernodeproc::Ptr{Cvoid}
    usercanonproc::Ptr{Cvoid}
    invarproc::Ptr{Cvoid}

    tc_level::Cint
    mininvarlevel::Cint
    maxinvarlevel::Cint
    invararg::Cint

    dispatch::Ptr{Cvoid}

    schreier::Cbool
    extra_options::Ptr{Cvoid}
end

"""
    NautyOptions(g::AbstractNautyGraph; digraph_or_loops=true, ignorelabels=false,
                 generators=false, exact_order=false)

Construct the options for running nauty on `g`, or on any other graph of the same type as `g`.

# Keyword arguments
- `digraph_or_loops`: must be `true` if the graph is directed or has loops.
  For an undirected graph without loops, `false` can make nauty faster, but it changes the canonical form.
- `ignorelabels`: if `true`, nauty treats all vertices as if they had the same label.
- `generators`: if `true`, the generators of the automorphism group are recorded.
- `exact_order`: if `true`, the [`order`](@ref) of the automorphism group is computed as an exact integer instead of a `Float64`.

!!! warning

    For an undirected graph with loops, `digraph_or_loops=false` leads to wrong results without an error.
    For a directed graph, it leads to an `ArgumentError` when nauty is run.
"""
@generated function NautyOptions(::DenseNautyGraph{D,W}; digraph_or_loops=true, ignorelabels=false,
        generators=false, exact_order=false) where {D,W}
    return :(_options(cglobal((:dispatch_graph, $(libnauty(W))), Cvoid), digraph_or_loops, ignorelabels,
            generators, exact_order))
end
@generated function NautyOptions(::SparseNautyGraph; digraph_or_loops=true, ignorelabels=false,
        generators=false, exact_order=false)
    return :(_options(cglobal((:dispatch_sparse, $(libnauty(UInt64))), Cvoid), digraph_or_loops, ignorelabels,
            generators, exact_order))
end

# Fill in the fields that this package does not expose. `dispatch_pointer` selects the dense or
# sparse version of nauty, and has to match the graph the options are used with.
@inline function _options(dispatch_pointer::Ptr{Cvoid}, digraph_or_loops, ignorelabels, generators, exact_order)
    return NautyOptions(1, digraph_or_loops, false, false, ignorelabels, false, 78,
            C_NULL, C_NULL,
            generators ? _GENERATOR_CALLBACK[] : C_NULL,
            exact_order ? _LEVEL_CALLBACK[] : C_NULL,
            C_NULL, C_NULL, C_NULL,
            100, 0, 1, 0,
            dispatch_pointer,
            false, C_NULL
    )
end

"""
    NautyOptions(options::NautyOptions; kwargs...)

Return a copy of `options` in which the fields given as keyword arguments are replaced.

# Keyword arguments
- `getcanon`, `digraph`, `writeautoms`, `writemarkers`, `defaultptn`, `cartesian`, `linelength`, `tc_level`, `mininvarlevel`, `maxinvarlevel`, `invararg`, `schreier`: the new value of the field with the same name.
- `generators`: if `true`, the generators of the automorphism group are recorded, and if `false`, they are not.
- `exact_order`: if `true`, the [`order`](@ref) of the automorphism group is computed as an exact integer, and if `false`, as a `Float64`.
"""
@inline function NautyOptions(options::NautyOptions;
        getcanon=options.getcanon, digraph=options.digraph, writeautoms=options.writeautoms,
        writemarkers=options.writemarkers, defaultptn=options.defaultptn,
        cartesian=options.cartesian, linelength=options.linelength, tc_level=options.tc_level,
        mininvarlevel=options.mininvarlevel, maxinvarlevel=options.maxinvarlevel,
        invararg=options.invararg, schreier=options.schreier,
        generators=nothing, exact_order=nothing)
    userautomproc = isnothing(generators) ? options.userautomproc : (generators ? _GENERATOR_CALLBACK[] : C_NULL)
    userlevelproc = isnothing(exact_order) ? options.userlevelproc : (exact_order ? _LEVEL_CALLBACK[] : C_NULL)
    return NautyOptions(getcanon, digraph, writeautoms, writemarkers, defaultptn, cartesian,
            linelength,
            options.outfile, options.userrefproc, userautomproc, userlevelproc,
            options.usernodeproc, options.usercanonproc, options.invarproc,
            tc_level, mininvarlevel, maxinvarlevel, invararg,
            options.dispatch,
            schreier, options.extra_options
    )
end

"""
    NautyStatistics

Statistics that nauty reports about a run.
The fields mirror nauty's `statsblk` structure, see the nauty user guide for a description of each field.
"""
mutable struct NautyStatistics
    grpsize1::Cdouble
    grpsize2::Cint
    numorbits::Cint
    numgenerators::Cint
    errstatus::Cint
    numnodes::Culong
    numbadleaves::Culong
    maxlevel::Cint
    tctotal::Culong
    canupdates::Culong
    invapplics::Culong
    invsuccesses::Culong
    invarsuclevel::Cint
end

"""
    NautyStatistics()

Construct statistics in which all fields are zero.
"""
NautyStatistics() = NautyStatistics(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

"""
    NautyBuffer

Working memory for a run of nauty.
A buffer holds everything that nauty writes to: its internal arrays, the canonical graph and the [`NautyStatistics`](@ref).

Every function that runs nauty allocates a new buffer, unless a buffer is passed as a keyword argument.
Passing the same buffer to many calls avoids these allocations.

!!! warning

    Every run of nauty overwrites the contents of the buffer.
    A buffer must therefore not be used by several tasks at the same time, and two graphs that are compared need two different buffers.
    The results that the functions of this package return are copies, which stay valid when the buffer is used again.

# Examples
```julia
buffer = NautyBuffer(first(graphs))
ids = [canonical_id(g; buffer) for g in graphs]
```
"""
mutable struct NautyBuffer{C}
    lab::Vector{Cint}
    ptn::Vector{Cint}
    orbits::Vector{Cint}
    canong::C
    statistics::NautyStatistics
end

"""
    NautyBuffer(g::AbstractNautyGraph)

Construct a buffer for running nauty on `g`.

The buffer can be used for every graph of the same type as `g`.
It is resized automatically if a graph has a different number of vertices.
"""
function NautyBuffer(g::DenseNautyGraph{D,W}) where {D,W}
    n = nv(g)
    return NautyBuffer(Vector{Cint}(undef, n), Vector{Cint}(undef, n), Vector{Cint}(undef, n),
            Graphset{W}(g.graphset.n, g.graphset.m), NautyStatistics())
end
function NautyBuffer(g::SparseNautyGraph)
    n = nv(g)
    # nauty owns the arrays behind a `SparseGraphRep` and grows them as it needs to, so the buffer
    # holds on to them and only hands them back once it is collected
    buffer = NautyBuffer(Vector{Cint}(undef, n), Vector{Cint}(undef, n), Vector{Cint}(undef, n),
            SparseGraphRep(), NautyStatistics())
    return finalizer(buffer -> _free_sparsegraphrep(buffer.canong), buffer)
end

# Size the buffer for `g` and fill in the colouring nauty starts from. `orbits`, `canong` and the
# statistics are written in full by every run, so they are left dirty rather than cleared.
function _prepare!(buffer::NautyBuffer, g::AbstractNautyGraph)
    n = nv(g)
    resize!(buffer.lab, n)
    resize!(buffer.ptn, n)
    resize!(buffer.orbits, n)
    vertexlabels2labptn!(buffer.lab, buffer.ptn, labels(g))
    _resize_canong!(buffer.canong, g)
    return buffer
end

function _resize_canong!(canong::Graphset, g::DenseNautyGraph)
    canong.n = g.graphset.n
    canong.m = g.graphset.m
    # exactly `n * m`, because `_copycanon!` and the hashing read the array as a whole
    resize!(canong.words, canong.n * canong.m)
    return canong
end
_resize_canong!(canong::SparseGraphRep, ::SparseNautyGraph) = canong # nauty sizes this itself

# Run nauty on `g`, leaving the canonical graph in `buffer.canong` and the canonical permutation in
# `buffer.lab`. Both are only valid until `buffer` is used again.
function _fillcanon!(buffer::NautyBuffer, g::AbstractNautyGraph, options::NautyOptions=NautyOptions(g))
    _checkoptions(g, options)
    _prepare!(buffer, g)

    collecting = has_automorphism_callbacks(options)
    collecting && _reset_automorphism_buffer!()
    _ccall_nauty(g, buffer.lab, buffer.ptn, buffer.orbits, options, buffer.statistics, buffer.canong)
    collecting && _check_automorphism_buffer()

    # nauty counts vertices from zero; convert to one-based indexing
    buffer.lab .+= 1
    buffer.orbits .+= 1
    return buffer
end

const _NO_ERROR = Cint(0)
# Allocating the generator and growing the buffers are the only operations in the callbacks that
# can fail, so running out of memory is the only error they can report.
const _OUT_OF_MEMORY = Cint(1)

# Task-local sink for nauty's callbacks. A callback must not throw, because that would unwind
# through nauty's C frames, so it records an error code that is checked once the run is over.
mutable struct AutomorphismBuffer
    generators::Vector{Vector{Int}}
    levelindices::Vector{Cint}
    errorcode::Cint
end
AutomorphismBuffer() = AutomorphismBuffer(Vector{Int}[], Cint[], _NO_ERROR)

const _AUTOMORPHISM_BUFFER_KEY = :nautygraphs_automorphism_buffer

@inline function automorphism_buffer()
    return get!(AutomorphismBuffer, task_local_storage(), _AUTOMORPHISM_BUFFER_KEY)::AutomorphismBuffer
end

# nauty calls this once per generator of the automorphism group. `perm` points at `n` zero-based
# images and is only valid for the duration of the call.
function _record_generator(::Cint, perm::Ptr{Cint}, ::Ptr{Cint}, ::Cint, ::Cint, n::Cint)
    buffer = automorphism_buffer()
    try
        # widening to `Int` and shifting off nauty's zero-based images happen in the same pass
        generator = Vector{Int}(undef, n)
        for i in Base.OneTo(Int(n))
            generator[i] = unsafe_load(perm, i) + 1
        end
        push!(buffer.generators, generator)
    catch
        buffer.errorcode = _OUT_OF_MEMORY
    end
    return
end

# nauty calls this once per level of its search tree. `index` is the index of that level's point
# stabilizer in the group above it, so the indices multiply to the exact order of the group.
function _record_level(::Ptr{Cint}, ::Ptr{Cint}, ::Cint, ::Ptr{Cint}, ::Ptr{Cvoid}, ::Cint,
        index::Cint, ::Cint, ::Cint, ::Cint, ::Cint)
    buffer = automorphism_buffer()
    try
        push!(buffer.levelindices, index)
    catch
        buffer.errorcode = _OUT_OF_MEMORY
    end
    return
end

@inline function has_automorphism_callbacks(options::NautyOptions)
    return options.userautomproc != C_NULL || options.userlevelproc != C_NULL
end

function _reset_automorphism_buffer!()
    buffer = automorphism_buffer()
    # the previous run's generators were handed to the caller, so emptying them would mutate an
    # object that is still in use; the level indices never escape and can keep their capacity
    buffer.generators = Vector{Int}[]
    empty!(buffer.levelindices)
    buffer.errorcode = _NO_ERROR
    return buffer
end

function _check_automorphism_buffer()
    automorphism_buffer().errorcode == _NO_ERROR || throw(OutOfMemoryError())
    return
end

"""
    AutomorphismGroup

The automorphism group of a graph, as returned by [`automorphism_group`](@ref) and [`nauty`](@ref).

Use [`order`](@ref), [`orbits`](@ref), [`orbit_partition`](@ref) and [`generators`](@ref) to access its properties.
"""
struct AutomorphismGroup{S,G}
    order::S
    orbits::Vector{Int}
    generators::G
end

"""
    order(autg::AutomorphismGroup)

Return the order of `autg`, which is the number of automorphisms in the group.

The result is an exact `BigInt` if the group was computed with `exact_order=true`.
Otherwise, it is a `Float64`, which is exact only for orders below about `10^10` and has a relative error of about `1e-16` for larger orders.
"""
order(autg::AutomorphismGroup) = autg.order

"""
    generators(autg::AutomorphismGroup)

Return a set of permutations that generate `autg`.
A generator `p` maps vertex `i` to vertex `p[i]`.

The identity is never included.
If the group contains only the identity, the set of generators is therefore empty.

Return `nothing` if the group was computed without `generators=true`.
"""
generators(autg::AutomorphismGroup) = autg.generators

"""
    orbits(autg::AutomorphismGroup)

Return the vertex orbits of `autg` as a vector `o`, where `o[i]` is the smallest vertex in the orbit of vertex `i`.
Two vertices `i` and `j` are in the same orbit if and only if `o[i] == o[j]`.

See also [`orbit_partition`](@ref), which returns every orbit as a separate vector.
"""
orbits(autg::AutomorphismGroup) = autg.orbits

"""
    orbit_partition(autg::AutomorphismGroup)

Return the vertex orbits of `autg` as a vector of vectors, each of which contains the vertices of one orbit.
The orbits are ordered by their smallest vertex, and the vertices of each orbit are in increasing order.

This function allocates one vector per orbit.
Use [`orbits`](@ref) if it is sufficient to know which orbit each vertex belongs to.
"""
function orbit_partition(autg::AutomorphismGroup)
    orbits = autg.orbits
    slots = zeros(Int, length(orbits))
    partition = Vector{Int}[]
    for v in eachindex(orbits)
        rep = orbits[v]
        if iszero(slots[rep])
            push!(partition, Int[])
            slots[rep] = length(partition)
        end
        push!(partition[slots[rep]], v)
    end
    return partition
end

# every orbit is labeled by its smallest vertex, so exactly one vertex per orbit labels itself
_countorbits(orbits) = count(v -> orbits[v] == v, eachindex(orbits))

# An exact order can run to hundreds of digits; truncate
function _printorder(io::IO, order)
    text = string(order)
    if get(io, :limit, false) && length(text) > 24
        print(io, first(text, 8), "…", last(text, 4), " (", length(text), " digits)")
    else
        print(io, text)
    end
    return
end

function Base.show(io::IO, autg::AutomorphismGroup)
    print(io, "AutomorphismGroup(order=")
    _printorder(io, autg.order)
    print(io, ", vertices=", length(autg.orbits), ", orbits=", _countorbits(autg.orbits))
    isnothing(autg.generators) || print(io, ", generators=", length(autg.generators))
    print(io, ")")
    return
end

function Base.show(io::IO, ::MIME"text/plain", autg::AutomorphismGroup)
    println(io, "AutomorphismGroup")
    print(io, "  order       ")
    _printorder(io, autg.order)
    println(io)
    println(io, "  vertices    ", length(autg.orbits))
    println(io, "  orbits      ", _countorbits(autg.orbits))
    print(io, "  generators  ", isnothing(autg.generators) ? "not computed" : length(autg.generators))
    return
end

# Rewrite the automorphism group in the vertex numbering that canonizing gives the graph. This
# runs on nauty's own arrays rather than on an `AutomorphismGroup`, whose type is only pinned down
# once the flags are known.
@inline function _recanonize!(orbits, canonperm, generators::Bool)
    # `canonperm` maps a canonical vertex to the vertex it came from, `inverse` maps back
    inverse = invperm(canonperm)
    scratch = similar(orbits)
    generators && _renumber_generators!(automorphism_buffer().generators, canonperm, inverse, scratch)
    _renumber_orbits!(orbits, canonperm, inverse, scratch)
    return
end

# an automorphism `a` becomes `k -> inverse[a[canonperm[k]]]`
function _renumber_generators!(gens, canonperm, inverse, scratch)
    for generator in gens
        copyto!(scratch, generator)
        for k in eachindex(generator)
            generator[k] = inverse[scratch[canonperm[k]]]
        end
    end
    return
end

function _renumber_orbits!(orbits, canonperm, inverse, scratch)
    copyto!(scratch, orbits)
    for k in eachindex(orbits)
        orbits[k] = inverse[scratch[canonperm[k]]]
    end
    # the old label is the smallest vertex of its orbit in the old numbering, which need not be the
    # smallest in the new one, so it only identifies the orbit here and has to be minimized again
    fill!(scratch, zero(eltype(scratch)))
    for k in eachindex(orbits)
        iszero(scratch[orbits[k]]) && (scratch[orbits[k]] = k)
    end
    for k in eachindex(orbits)
        orbits[k] = scratch[orbits[k]]
    end
    return
end

function nauty end

"""
    nauty(g::AbstractNautyGraph; canonize=false, buffer=NautyBuffer(g), options...)

Compute a graph `g`'s canonical permutation and [`AutomorphismGroup`](@ref).

The automorphism group always contains the vertex orbits and the group order as a `Float64`.
The generators and the exact group order require additional work and are only computed if `generators=true` or `exact_order=true` is passed.

# Keyword arguments
- `canonize`: if `true`, `g` is additionally canonized in-place.
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.
- `options...`: all other keyword arguments are passed to [`NautyOptions`](@ref).
  These are `digraph_or_loops`, `ignorelabels`, `generators` and `exact_order`.

!!! warning

    Options such as `digraph_or_loops` and `ignorelabels` change the canonical form.
    With `canonize=true`, the vertices of `g` are then permuted into the canonical order for these options, which differs from the order that [`canonize!`](@ref) produces by default.
    Canonical forms are only comparable with `==` if they were computed with the same options.

!!! warning

    With `canonize=true`, the orbits and generators of the returned group refer to the vertex numbering of the canonized graph, and not to the numbering of `g` before the call.

See also [`automorphism_group`](@ref), [`canonize!`](@ref) and [`canonical_permutation`](@ref).
"""
function nauty(g::AbstractNautyGraph; canonize=false, buffer=NautyBuffer(g), options...)
    # the two collecting options are read back out because the group is built here; their names are
    # part of `options`' type, so this stays as inferable as spelling them out would be
    generators = get(values(options), :generators, false)
    exact_order = get(values(options), :exact_order, false)

    canonperm, orbits, statistics = _nauty(g, NautyOptions(g; options...), canonize, buffer)
    canonize && _recanonize!(orbits, canonperm, generators)
    return canonperm, _automorphism_group(statistics, orbits, generators, exact_order)
end

"""
    nauty(g::AbstractNautyGraph, options::NautyOptions; canonize=false, buffer=NautyBuffer(g))

Compute a graph `g`'s canonical permutation and [`AutomorphismGroup`](@ref), using the given `options` to run nauty.

The automorphism group always contains the vertex orbits and the group order as a `Float64`.
The generators and the exact group order require additional work and are only computed if `options` were constructed with `generators=true` or `exact_order=true`.

# Keyword arguments
- `canonize`: if `true`, `g` is additionally canonized in-place.
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.

!!! warning

    Options such as `digraph_or_loops` and `ignorelabels` change the canonical form.
    With `canonize=true`, the vertices of `g` are then permuted into the canonical order for these options, which differs from the order that [`canonize!`](@ref) produces by default.
    Canonical forms are only comparable with `==` if they were computed with the same options.

!!! warning

    With `canonize=true`, the orbits and generators of the returned group refer to the vertex numbering of the canonized graph, and not to the numbering of `g` before the call.

See also [`automorphism_group`](@ref), [`canonize!`](@ref) and [`canonical_permutation`](@ref).
"""
function nauty(g::AbstractNautyGraph, options::NautyOptions; canonize=false, buffer=NautyBuffer(g))
    generators = options.userautomproc != C_NULL
    canonperm, orbits, statistics = _nauty(g, options, canonize, buffer)
    canonize && _recanonize!(orbits, canonperm, generators)
    return canonperm, _automorphism_group(statistics, orbits,
            generators, options.userlevelproc != C_NULL)
end

# Return `true` if nauty computes the same canonical form of `g` with `options` as with the default
# options. Every field is compared, except for those that only control nauty's output and the two
# callbacks that record the automorphism group.
function _isdefaultcanon(g::AbstractNautyGraph, options::NautyOptions)
    default = NautyOptions(g)
    return options.getcanon == default.getcanon &&
        options.digraph == default.digraph &&
        options.defaultptn == default.defaultptn &&
        options.userrefproc == default.userrefproc &&
        options.usernodeproc == default.usernodeproc &&
        options.usercanonproc == default.usercanonproc &&
        options.invarproc == default.invarproc &&
        options.tc_level == default.tc_level &&
        options.mininvarlevel == default.mininvarlevel &&
        options.maxinvarlevel == default.maxinvarlevel &&
        options.invararg == default.invararg &&
        options.dispatch == default.dispatch &&
        options.schreier == default.schreier &&
        options.extra_options == default.extra_options
end
_isdefaultcanon(::AbstractNautyGraph, ::Nothing) = true

# `nothing` stands for the default options of the graph that nauty runs on.
@inline _resolveoptions(g::AbstractNautyGraph, ::Nothing) = NautyOptions(g)
@inline _resolveoptions(::AbstractNautyGraph, options::NautyOptions) = options

# Return `true` if the stored vertex order of `g` is its canonical form for `options`, in which case
# nauty does not have to be called. A graph is only marked as canonical for the default options.
@inline _hascanonform(g::AbstractNautyGraph, options) = iscanon(g) && _isdefaultcanon(g, options)

function _checkoptions(g::AbstractNautyGraph, options::NautyOptions)
    if options.dispatch != NautyOptions(g).dispatch
        throw(ArgumentError("Nauty options need to match the type of the input graph. Make sure to instantiate options with `NautyOptions(g)` for a graph `g` of the same type as the input graph."))
    end
    if is_directed(g) && !isone(options.digraph)
        throw(ArgumentError("Nauty options need to match the directedness of the input graph. Make sure to instantiate options with `digraph=true` if the input graph is directed."))
    end
    if !isone(options.getcanon)
        # Right now, all implemented functionality is based on computing the canonical form, so it makes no sense to run nauty without computing it.
        throw(ArgumentError("`options.getcanon` needs to be enabled."))
    end
    return
end

# Everything `nauty` does apart from building the `AutomorphismGroup`, which its callers assemble
# themselves so that the keyword method can fold its flags away and infer a concrete type.
function _nauty(g::AbstractNautyGraph, options::NautyOptions, canonize, buffer::NautyBuffer)
    _fillcanon!(buffer, g, options)
    canonize && _copycanon!(g, buffer.canong, buffer.lab, _isdefaultcanon(g, options))

    # both of these are handed to the caller and outlive the buffer, so they get copied out
    return Vector{Int}(buffer.lab), Vector{Int}(buffer.orbits), buffer.statistics
end


@generated function _ccall_nauty(g::DenseNautyGraph{D,W}, lab, ptn, orbits, options, statistics, canong) where {D,W}
    return quote @ccall $(libnauty(g)).densenauty(
        g.graphset.words::Ref{W},
        lab::Ref{Cint},
        ptn::Ref{Cint},
        orbits::Ref{Cint},
        Ref(options)::Ref{NautyOptions},
        Ref(statistics)::Ref{NautyStatistics},
        g.graphset.m::Cint,
        g.graphset.n::Cint,
        canong.words::Ref{W})::Cvoid end
end
@generated function _ccall_nauty(g::SparseNautyGraph, lab, ptn, orbits, options, statistics, canong)
    return quote 
        @ccall $(libnauty(g)).sparsenauty(
        Ref(g)::Ref{SparseGraphRep},
        lab::Ref{Cint},
        ptn::Ref{Cint},
        orbits::Ref{Cint},
        Ref(options)::Ref{NautyOptions},
        Ref(statistics)::Ref{NautyStatistics},
        Ref(canong)::Ref{SparseGraphRep})::Cvoid end
end

"""
    automorphism_group(g::AbstractNautyGraph; buffer=NautyBuffer(g), options=nothing)

Return the [`AutomorphismGroup`](@ref) of `g`, including its exact order, its vertex orbits and its generators.

Use [`nauty`](@ref) to obtain the canonical permutation as well, or to skip the computation of the generators or of the exact order.

# Keyword arguments
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.
- `options`: the [`NautyOptions`](@ref) that nauty is run with.
  By default, the default options for `g` are used.
"""
function automorphism_group(g::AbstractNautyGraph; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing)
    collecting = NautyOptions(_resolveoptions(g, options); generators=true, exact_order=true)
    _, orbits, statistics = _nauty(g, collecting, false, buffer)
    return _automorphism_group(statistics, orbits, true, true)
end

@inline function _automorphism_group(statistics::NautyStatistics, orbits, generators, exact_order)
    # nauty splits the order into a mantissa and a power of ten to keep it in range
    approximate = statistics.grpsize1 * exp10(statistics.grpsize2)
    # the common case touches neither the buffer nor task-local storage
    generators || exact_order || return AutomorphismGroup(approximate, orbits, nothing)

    buffer = automorphism_buffer()
    return AutomorphismGroup(exact_order ? prod(big, buffer.levelindices; init=big(1)) : approximate,
            orbits, generators ? buffer.generators : nothing)
end

"""
    canonize!(g::AbstractNautyGraph; buffer=NautyBuffer(g), options=nothing)

Reorder `g`'s vertices into canonical order and return the permutation used.

# Keyword arguments
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.
- `options`: the [`NautyOptions`](@ref) that nauty is run with.
  By default, the default options for `g` are used.
  Canonical forms are only comparable if they were computed with the same options.
  With options that change the canonical form, `g` is not marked as canonical (see [`iscanon`](@ref)), so later calls run nauty again.

See also [`nauty`](@ref) and [`canonical_permutation`](@ref) for other tools related to canonization.
"""
function canonize! end

function canonize!(g::AbstractNautyGraph; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing)
    _hascanonform(g, options) && return collect(1:nv(g))
    _fillcanon!(buffer, g, _resolveoptions(g, options))
    _copycanon!(g, buffer.canong, buffer.lab, _isdefaultcanon(g, options))
    return Vector{Int}(buffer.lab)
end

"""
    canonical(g::AbstractNautyGraph; buffer=NautyBuffer(g), options=nothing)

Return a canonized copy of `g` and the canonical permutation, without modifying `g`.

# Keyword arguments
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.
- `options`: the [`NautyOptions`](@ref) that nauty is run with.
  By default, the default options for `g` are used.
  Canonical forms are only comparable if they were computed with the same options.

See also [`canonize!`](@ref), which canonizes `g` in-place and returns only the permutation.
"""
function canonical end

function canonical(g::AbstractNautyGraph; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing)
    h = copy(g)
    return h, canonize!(h; buffer, options)
end

function canonical(g::DenseNautyGraph{D,W}; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing) where {D,W}
    _hascanonform(g, options) && return copy(g), collect(1:nv(g))
    _fillcanon!(buffer, g, _resolveoptions(g, options))
    # the buffer keeps its own `canong`, so the new graph gets a copy of it
    return DenseNautyGraph{D,W}(copy(buffer.canong), g._labels[buffer.lab], g.ne, _isdefaultcanon(g, options)),
            Vector{Int}(buffer.lab)
end

# `canonize!`, `is_isomorphic` and `canonical_id` do not call nauty for a graph that is marked as
# canonical, so `iscanon` must only be `true` for the canonical form of the default options.
function _copycanon!(g::DenseNautyGraph, canong::Graphset, canonperm, iscanon::Bool)
    copy!(g.graphset, canong)
    permute!(g._labels, canonperm)
    g.iscanon = iscanon
    return
end
function _copycanon!(g::SparseNautyGraph, canong::SparseGraphRep, canonperm, iscanon::Bool)
    _unsafe_copyfromsparsegraphrep!(g, canong)
    permute!(g._labels, canonperm)
    g.iscanon = iscanon
    return
end


"""
    canonical_permutation(g::AbstractNautyGraph; buffer=NautyBuffer(g), options=nothing)

Return the permutation `p` needed to canonize `g`, meaning that `g[p]` is canonical.

# Keyword arguments
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.
- `options`: the [`NautyOptions`](@ref) that nauty is run with.
  By default, the default options for `g` are used.
  Canonical forms are only comparable if they were computed with the same options.

See also [`nauty`](@ref) and [`canonize!`](@ref) for other tools related to canonization.
"""
function canonical_permutation end

function canonical_permutation(g::AbstractNautyGraph; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing)
    _hascanonform(g, options) && return collect(1:nv(g))
    _fillcanon!(buffer, g, _resolveoptions(g, options))
    return Vector{Int}(buffer.lab)
end

"""
    is_isomorphic(g::AbstractNautyGraph, h::AbstractNautyGraph;
                  buffers=(NautyBuffer(g), NautyBuffer(h)), options=nothing)

Check whether two graphs `g` and `h` are isomorphic to each other by comparing their canonical forms.

# Keyword arguments
- `buffers`: the two [`NautyBuffer`](@ref)s that are used as working memory, one for each graph.
  Pass two preallocated buffers to avoid allocations in repeated calls.
- `options`: the [`NautyOptions`](@ref) that nauty is run with for both graphs.
  By default, the default options for each graph are used.
  If `options` are passed, `g` and `h` must have the same type.
"""
function is_isomorphic end

function is_isomorphic(g::DenseNautyGraph, h::DenseNautyGraph; buffers=(NautyBuffer(g), NautyBuffer(h)),
        options::Union{Nothing,NautyOptions}=nothing)
    _hascanonform(g, options) && _hascanonform(h, options) && return g == h
    return _is_isomorphic(g, h, buffers..., options)
end

function is_isomorphic(g::SparseNautyGraph, h::SparseNautyGraph; buffers=(NautyBuffer(g), NautyBuffer(h)),
        options::Union{Nothing,NautyOptions}=nothing)
    _hascanonform(g, options) && _hascanonform(h, options) && return g == h
    return _is_isomorphic(g, h, buffers..., options)
end

# Both canonical forms have to be alive at once to be compared, so this takes a buffer per graph.
# Running both graphs through a single buffer would compare the second result against itself.
function _is_isomorphic(g, h, bufferg::NautyBuffer, bufferh::NautyBuffer, options)
    bufferg === bufferh && throw(ArgumentError("comparing two graphs needs two distinct buffers"))
    _fillcanon!(bufferg, g, _resolveoptions(g, options))
    _fillcanon!(bufferh, h, _resolveoptions(h, options))
    return bufferg.canong == bufferh.canong &&
           view(g._labels, bufferg.lab) == view(h._labels, bufferh.lab)
end
≃(g::AbstractNautyGraph, h::AbstractNautyGraph) = is_isomorphic(g, h)

"""
    canonical_id(g::AbstractNautyGraph; buffer=NautyBuffer(g), options=nothing)

Hash the canonical version of `g`, using the first 128 bits returned by the SHA256 algorithm.

`is_isomorphic(g1, g2)` implies `canonical_id(g1) == canonical_id(g2)`, so differing ids prove that `g1` and `g2` are not isomorphic.
Equal ids imply isomorphism only up to hash collisions.

!!! note

    `canonical_id` computes different results depending on whether the input is a dense `NautyGraph` or sparse `SpNautyGraph`, meaning that different graph
    types _cannot_ be compared using their canonical ids.

# Keyword arguments
- `buffer`: the [`NautyBuffer`](@ref) that is used as working memory.
  Pass a preallocated buffer to avoid allocations in repeated calls.
- `options`: the [`NautyOptions`](@ref) that nauty is run with.
  By default, the default options for `g` are used.
  Canonical ids are only comparable if they were computed with the same options.
"""
function canonical_id(::AbstractNautyGraph) end

function canonical_id(g::DenseNautyGraph; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing)
    if _hascanonform(g, options)
        return _SHAhash(g.graphset, g._labels)
    else
        # nothing here outlives the buffer, so it is read rather than copied out
        _fillcanon!(buffer, g, _resolveoptions(g, options))
        return _SHAhash(buffer.canong, @view g._labels[buffer.lab])
    end
end

function canonical_id(g::SparseNautyGraph; buffer::NautyBuffer=NautyBuffer(g),
        options::Union{Nothing,NautyOptions}=nothing)
    # needs to work for 0 vertices
    if _hascanonform(g, options)
        return _SHAhash_adjacency(g, g._labels)
    else
        _fillcanon!(buffer, g, _resolveoptions(g, options))
        sortlists!(buffer.canong)
        return _SHAhash_adjacency(buffer.canong, @view g._labels[buffer.lab])
    end
end

# Hash the bytes of `x` in little-endian order, without copying it into a buffer first.
# Both conditions are compile-time constants, so the byte swap is only ever compiled on a
# big-endian host, where it is not performance critical.
@inline function _shaupdate!(ctx, x::AbstractArray)
    isempty(x) && return ctx
    y = ENDIAN_BOM == 0x04030201 || sizeof(eltype(x)) == 1 ? x : map(htol, x)
    SHA.update!(ctx, vec(reinterpret(UInt8, y)))
    return ctx
end
# Hash the packed words rather than the `n^2` entries of the matrix.
# `m` can exceed the minimum after vertex removals, so the padding words have to be dropped.
_shaupdate!(ctx, gs::Graphset) = _shaupdate!(ctx, _maybe_copy_active_words(gs))

_digest(ctx) = reinterpret(UInt128, SHA.digest!(ctx))[1]

function _SHAhash(xs...)
    ctx = SHA.SHA256_CTX()
    foreach(x -> _shaupdate!(ctx, x), xs)
    return _digest(ctx)
end

function _SHAhash_adjacency(sg, labels)
    if length(labels) != sg.nv
        throw(ArgumentError("got $(length(labels)) labels for a graph on $(sg.nv) vertices"))
    end
    ctx = SHA.SHA256_CTX()
    for adjacency in _fadjs_0based(sg)
        _shaupdate!(ctx, adjacency)
    end
    _shaupdate!(ctx, labels)
    return _digest(ctx)
end
