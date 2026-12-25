"""
    SparseNautyGraph{D}

Sparse graph format compatible with nauty. Can be directed (`D = true`) or undirected (`D = false`).
This graph format stores the adjacency matrix as an edgelist. Repeated modifications to the graph
may result in suboptimal memory usage.
"""
mutable struct SparseNautyGraph{D} <: AbstractNautyGraph{Int}
    nv::Int              # number of vertices
    nde::Int             # number of directed edges
    v::Vector{Csize_t}   # positions of vertices in edgelist (zero-based)
    d::Vector{Cint}      # vertex degrees
    e::Vector{Cint}      # edgelist (zero-based)
    _labels::Vector{Int} # vertex labels
    iscanon::Bool
    _freeslot::Int       # lower bound for the index of the first free entry of `e`
    _nloops::Int         # number of self-loops, stored so that `ne` does not have to count them
end

"""
    SpNautyGraph

Sparse undirected graph format compatible with nauty, which represents the graph via an edgelist. 
Repeated modifications to a `SpNautyGraph` may result in suboptimal memory usage.
Alias for `SparseNautyGraph{false}`.

See also [`NautyGraph`](@ref), [`NautyDiGraph`](@ref), and [`SpNautyDiGraph`](@ref) for other nauty-compatible graph formats.

"""
const SpNautyGraph = SparseNautyGraph{false}

"""
    SpNautyDiGraph

Sparse directed graph format compatible with nauty, which represents the graph via an edgelist. 
Repeated modifications to a `SpNautyGraph` may result in suboptimal memory usage.
Alias for `SparseNautyGraph{true}`.

See also [`NautyGraph`](@ref), [`NautyDiGraph`](@ref), and [`SpNautyGraph`](@ref) for other nauty-compatible graph formats.
"""
const SpNautyDiGraph = SparseNautyGraph{true}

const NONEIGHBOR = -1

"""
    SparseNautyGraph{D}(n::Integer; [vertex_labels, ne=n]) where {D}

Construct a `SparseNautyGraph` on `n` vertices and 0 edges. 
Can be directed (`D = true`) or undirected (`D = false`).
Vertex labels can optionally be specified. If `ne` is provided, enough 
memory for `ne` optimally packed edges is allocated.
"""
function SparseNautyGraph{D}(n::Integer; vertex_labels=nothing, ne=n) where {D}
    if !isnothing(vertex_labels) && n != length(vertex_labels)
        throw(ArgumentError("The number of vertices is not compatible with the length of `vertex_labels`."))
    end
    v = zeros(Csize_t, n)
    d = zeros(Cint, n)
    e = NONEIGHBOR * ones(Cint, ne) # encode unused values as NONEIGHBOR (== -1)
    if isnothing(vertex_labels)
        vertex_labels = zeros(Int, n)
    else
        vertex_labels = copy(vertex_labels)
    end
    return SparseNautyGraph{D}(n, 0, v, d, e, vertex_labels, false, 1, 0)
end

"""
    SparseNautyGraph{D}(; vertex_labels) where {D}

Construct a vertex-labeled `SparseNautyGraph` on `length(vertex_labels)` vertices and 0 edges.
Can be directed (`D = true`) or undirected (`D = false`).
"""
function SparseNautyGraph{D}(; vertex_labels) where {D}
    return SparseNautyGraph{D}(length(vertex_labels); vertex_labels)
end

"""
    SparseNautyGraph{D}(A::AbstractMatrix; [vertex_labels]) where {D}

Construct a `SparseNautyGraph{D}` from the adjacency matrix `A`.
If `A[i][j] != 0`, an edge `(i, j)` is inserted. `A` must be a square matrix.
The graph can be directed (`D = true`) or undirected (`D = false`). If `D = false`, `A` must be symmetric.
Vertex labels can optionally be specified.
"""
function SparseNautyGraph{D}(A::AbstractMatrix; vertex_labels=nothing) where {D}
    n, m = size(A)
    isequal(n, m) || throw(ArgumentError("Adjacency / distance matrices must be square"))
    D || issymmetric(A) || throw(ArgumentError("Adjacency / distance matrices must be symmetric"))

    # every nonzero entry is stored as one directed edge, so this is the exact number of entries
    g = SparseNautyGraph{D}(n; vertex_labels, ne=count(!iszero, A))
    for i in axes(A, 1), j in axes(A, 2)
        A[i, j] != 0 && _add_directed_edge!(g, i, j)
    end
    return g
end

"""
    SparseNautyGraph{D}(edge_list::Vector{<:AbstractEdge}; [vertex_labels]) where {D}

Construct a `SparseNautyGraph` from a vector of edges.
The number of vertices is the highest that is used in an edge in `edge_list`.
The graph can be directed (`D = true`) or undirected (`D = false`).
Vertex labels can optionally be specified.
"""
function SparseNautyGraph{D}(edge_list::Vector{<:AbstractEdge}; vertex_labels=nothing) where {D}
    nvg = 0
    for e in edge_list
        nvg = max(nvg, src(e), dst(e))
    end

    g = SparseNautyGraph{D}(nvg; vertex_labels, ne=0)
    return _fill_from_edges!(g, edge_list)
end

# Fill the neighborlists of an edgeless graph `g` in a single pass. Adding the edges one by one is slower,
# because an edge that is inserted at an occupied position shifts all later entries of the edge list.
function _fill_from_edges!(g::SparseNautyGraph{D}, edge_list) where {D}
    # after sorting, the neighbors of each vertex are contiguous and duplicate edges are adjacent
    stored = Vector{Tuple{Int,Int}}(undef, 0)
    sizehint!(stored, D ? length(edge_list) : 2 * length(edge_list))
    for edge in edge_list
        s, d = Int(src(edge)), Int(dst(edge))
        (has_vertex(g, s) && has_vertex(g, d)) || continue
        push!(stored, (s, d))
        (D || s == d) || push!(stored, (d, s))
    end
    sort!(stored)

    resize!(g.e, length(stored))
    written = 0
    loops = 0
    for (k, (s, d)) in enumerate(stored)
        k > 1 && stored[k - 1] == (s, d) && continue
        written += 1
        g.e[written] = one2zero(d)
        iszero(g.d[s]) && (g.v[s] = written - 1)
        g.d[s] += 1
        s == d && (loops += 1)
    end

    resize!(g.e, written)
    g.nde = written
    g._freeslot = written + 1
    g._nloops = loops
    return g
end

function SparseNautyGraph{D}(g::AbstractGraph; vertex_labels=nothing) where {D}
    # A directed graph that is copied into a directed graph stores every edge once. In all other cases, up to two
    # entries per edge are needed, and `trim_edgelist!` removes the unused ones.
    nedges = is_directed(g) && D ? ne(g) : 2ne(g)

    ng = if g isa AbstractNautyGraph
            SparseNautyGraph{D}(nv(g); vertex_labels=isnothing(vertex_labels) ? labels(g) : vertex_labels, ne=nedges)
        else
            SparseNautyGraph{D}(nv(g); vertex_labels, ne=nedges)
    end

    for v in vertices(g)
        neighs = is_directed(g) && is_directed(ng) ? outneighbors : all_neighbors
        for n in neighs(g, v)
            _add_directed_edge!(ng, v, n)
        end
    end
    trim_edgelist!(ng)
    return ng
end
SparseNautyGraph(g::AbstractGraph; vertex_labels=nothing) = SparseNautyGraph{is_directed(g)}(g; vertex_labels)

function Base.copy(g::G) where {G<:SparseNautyGraph}
    return G(g.nv, g.nde, copy(g.v), copy(g.d), copy(g.e), copy(g._labels), g.iscanon, g._freeslot,
            g._nloops)
end
function Base.copy!(dest::G, src::G) where {G<:SparseNautyGraph}
    copy!(dest.v, src.v)
    copy!(dest.d, src.d)
    copy!(dest.e, src.e)
    copy!(dest._labels, src._labels)

    dest.nv = src.nv
    dest.nde = src.nde
    dest.iscanon = src.iscanon
    dest._freeslot = src._freeslot
    dest._nloops = src._nloops
    return dest
end

Base.show(io::Core.IO, g::SparseNautyGraph{false}) = print(io, "{$(nv(g)), $(ne(g))} undirected SparseNautyGraph")
Base.show(io::Core.IO, g::SparseNautyGraph{true}) = print(io, "{$(nv(g)), $(ne(g))} directed SparseNautyGraph")

function Base.hash(g::SparseNautyGraph, h::UInt)
    return hash(labels(g), hash(vertices(g), hash(edges(g), h)))
end

libnauty(::SparseNautyGraph) = nauty_jll.libnautyTL
libnauty(::Type{<:SparseNautyGraph}) = nauty_jll.libnautyTL

@inline one2zero(x) = x - one(x)
@inline zero2one(x) = x + one(x)

# C-compatible representation of a sparsenautygraph
mutable struct SparseGraphRep
    nde::Csize_t
    v::Ptr{Csize_t}
    nv::Cint
    d::Ptr{Cint}
    e::Ptr{Cint}
    w::Ptr{Cint}
    vlen::Csize_t
    dlen::Csize_t
    elen::Csize_t
    wlen::Csize_t
end
function SparseGraphRep()
    return SparseGraphRep(0, C_NULL, 0, C_NULL, C_NULL, C_NULL, 0, 0, 0, 0)
end

libnauty(::SparseGraphRep) = nauty_jll.libnautyTL
libnauty(::Type{SparseGraphRep}) = nauty_jll.libnautyTL

function Base.cconvert(::Type{Ref{SparseGraphRep}}, sref::Ref{<:SparseNautyGraph})
    s = sref[]
    cstr = SparseGraphRep(s.nde, pointer(s.v), s.nv, pointer(s.d), pointer(s.e), C_NULL, length(s.v), length(s.d), length(s.e), 0)
    return (s, cstr)
end
function Base.unsafe_convert(::Type{Ref{SparseGraphRep}}, x::Tuple{<:SparseNautyGraph,SparseGraphRep})
    _, cstr = x
    return convert(Ptr{SparseGraphRep}, pointer_from_objref(cstr))
end

@generated function sortlists!(g::SparseNautyGraph)
    # Sort the lists in the graph rep into reference order, as defined by nauty
    return quote
        @ccall $(libnauty(g)).sortlists_sg(Ref(g)::Ref{SparseGraphRep})::Cvoid
    end
end
@generated function sortlists!(g::SparseGraphRep)
    # Sort the lists in the graph rep into reference order, as defined by nauty
    return quote
        @ccall $(libnauty(g)).sortlists_sg(Ref(g)::Ref{SparseGraphRep})::Cvoid
    end
end

function _unsafe_copyfromsparsegraphrep!(g::SparseNautyGraph, srep::SparseGraphRep)
    # nauty never shrinks these arrays, so in a reused buffer they can be longer than the graph. The entries
    # behind `nv` and `nde` belong to an earlier run and are not copied.
    _unsafe_copy!(g.e, srep.e, srep.nde)
    _unsafe_copy!(g.v, srep.v, srep.nv)
    _unsafe_copy!(g.d, srep.d, srep.nv)
    # nauty stores the neighborlists without gaps, but not in sorted order. There is no free entry, and the
    # lists are sorted here.
    g._freeslot = length(g.e) + 1
    sortlists!(g)
    return
end
# Resize `dest` to `n` entries and copy them from `src`. In contrast to `unsafe_wrap`, this does not allocate.
function _unsafe_copy!(dest::Vector{T}, src::Ptr{T}, n::Integer) where {T}
    resize!(dest, n)
    GC.@preserve dest unsafe_copyto!(pointer(dest), src, n)
    return dest
end
function _free_sparsegraphrep(srep::SparseGraphRep)
    _sparsenautyfree(srep.e)
    _sparsenautyfree(srep.v)
    _sparsenautyfree(srep.d)
    return
end
@generated function _sparsenautyfree(arr::Ptr{T}) where {T}
    return quote
        @ccall $(libnauty(SparseNautyGraph)).free(arr::Ptr{T})::Cvoid
    end
end

@generated function Base.:(==)(g::SparseNautyGraph{D1}, h::SparseNautyGraph{D2}) where {D1, D2}
    return quote D1 == D2 && 
    labels(g) == labels(h) && 
    Bool(@ccall $(libnauty(g)).aresame_sg(Ref(g)::Ref{SparseGraphRep}, Ref(h)::Ref{SparseGraphRep})::Cint)
    end
end

@generated function Base.:(==)(g::SparseGraphRep, h::SparseGraphRep)
    return quote 
    Bool(@ccall $(libnauty(g)).aresame_sg(Ref(g)::Ref{SparseGraphRep}, Ref(h)::Ref{SparseGraphRep})::Cint)
    end
end

Graphs.nv(g::SparseNautyGraph) = g.nv
function Graphs.ne(g::SparseNautyGraph)
    is_directed(g) && return g.nde
    # an undirected edge is stored twice unless it is a self-loop, which is stored once
    return (g.nde + g._nloops) ÷ 2
end
Graphs.vertices(g::SparseNautyGraph) = Base.OneTo(g.nv)
Graphs.has_vertex(g::SparseNautyGraph, v::Integer) = v ∈ vertices(g)
function Graphs.has_edge(g::SparseNautyGraph, s::Integer, d::Integer)
    (has_vertex(g, s) && has_vertex(g, d)) || return false
    for i in outneighbors(g, s)
        i == d && return true
    end
    return false
end

@inline function Graphs.outdegree(g::SparseNautyGraph, v::Integer)
    # following the Graph.jl implementation, there is no boundscheck here
    return g.d[v]
end
@inline function _fadj_0based(g::SparseNautyGraph, v::Integer)
    # return the adjacency of vertex `v` as a view into the edge list
    # the resulting indices are zero-based
    return @view g.e[(zero2one(g.v[v])):(g.v[v] + g.d[v])]
end
@inline function _fadj_0based(g::SparseGraphRep, v::Integer)
    # return the adjacency of vertex `v` as an array over nauty's edge list
    # the resulting indices are zero-based
    offset, degree = _adjacencybounds(g, v)
    return unsafe_wrap(Array, g.e + offset * sizeof(Cint), degree)
end

# Return the position of the neighbors of vertex `v` in the edge list as a zero-based offset and a length.
@inline _adjacencybounds(g::SparseGraphRep, v::Integer) = (unsafe_load(g.v, v), unsafe_load(g.d, v))
@inline _adjacencybounds(g::SparseNautyGraph, v::Integer) = (g.v[v], g.d[v])

# Return the edge list as an array.
@inline _edgelist(g::SparseNautyGraph) = g.e
@inline function _edgelist(g::SparseGraphRep)
    # for a graph without edges, the pointer is null and must not be wrapped
    return iszero(g.nde) ? Cint[] : unsafe_wrap(Array, g.e, g.nde)
end

@inline _adjacencyview(edgelist, offset, degree) = @view edgelist[(offset + 1):(offset + degree)]

# Return an iterator over the neighbors of every vertex of `g`, as zero-based views into the edge list. In
# contrast to a call of `_fadj_0based` per vertex, nauty's edge array is wrapped only once.
@inline function _fadjs_0based(g)
    edgelist = _edgelist(g)
    return (_adjacencyview(edgelist, _adjacencybounds(g, v)...) for v in Base.OneTo(Int(g.nv)))
end
@inline function Graphs.outneighbors(g::SparseNautyGraph, v::Integer)
    # following the Graph.jl implementation, there is no boundscheck here
    return (zero2one(g.e[i]) for i in (zero2one(g.v[v])):(g.v[v] + g.d[v]))
end
@inline function Graphs.indegree(g::SparseNautyGraph, v::Integer)
    # following the Graph.jl implementation, there is no boundscheck here
    is_directed(g) || return outdegree(g, v)
    # Every entry of the edge list that is equal to `v` is an edge into `v`. Free entries hold `NONEIGHBOR` and
    # are never equal to a vertex. This takes one pass over the edge list instead of a `has_edge` call per vertex.
    return count(==(one2zero(Cint(v))), g.e)
end
@inline function Graphs.inneighbors(g::SparseNautyGraph, v::Integer)
    # following the Graph.jl implementation, there is no boundscheck here
    return is_directed(g) ? (i for i in vertices(g) if has_edge(g, i, v)) : outneighbors(g, v)
end

function Graphs.edges(g::SparseNautyGraph)
    return SimpleEdgeIter(g)
end
Base.eltype(::Type{<:SimpleEdgeIter{<:SparseNautyGraph{false}}}) = Graphs.SimpleGraphEdge{Int}
Base.eltype(::Type{<:SimpleEdgeIter{<:SparseNautyGraph{true}}}) = Graphs.SimpleDiGraphEdge{Int}
function Base.iterate(eit::SimpleEdgeIter{<:SparseNautyGraph})
    return Base.iterate(eit, (1, 1))
end
function Base.iterate(eit::SimpleEdgeIter{<:SparseNautyGraph}, state)
    g = eit.g
    n = nv(g)
    n == 0 && return nothing

    i, nidx = state

    while nidx > g.d[i]
        i += 1
        nidx = 1
        i > n && return nothing
    end

    w = zero2one(g.e[g.v[i] + nidx])

    # `w` is a neighbor of `i`, so for an undirected graph with `w < i` the edge was already returned as `(w, i)`
    if !is_directed(g) && w < i
        return Base.iterate(eit, (i, nidx + 1))
    else
        return Graphs.SimpleEdge{Int}(i, w), (i, nidx + 1)
    end
end
function Base.:(==)(e1::SimpleEdgeIter{<:SparseNautyGraph}, e2::SimpleEdgeIter{<:SparseNautyGraph})
    g = e1.g
    h = e2.g

    ne(g) == ne(h) || return false
    m = min(nv(g), nv(h))

    for i in 1:m
        _fadj_0based(g, i) == _fadj_0based(h, i) || return false
    end
    nv(g) == nv(h) && return true
    for i in (m + 1):nv(g)
        isempty(_fadj_0based(g, i)) || return false
    end
    for i in (m + 1):nv(h)
        isempty(_fadj_0based(h, i)) || return false
    end
    return true
end
function Base.:(==)(e1::SimpleEdgeIter{<:SparseNautyGraph}, e2::SimpleEdgeIter{<:Graphs.SimpleGraphs.AbstractSimpleGraph})
    g = e1.g
    h = e2.g

    ne(g) == ne(h) || return false
    is_directed(g) == is_directed(h) || return false

    m = min(nv(g), nv(h))
    
    for i in 1:m
        neighs_g = _fadj_0based(g, i)
        neighs_h = Graphs.SimpleGraphs.fadj(h, i)
        length(neighs_g) == length(neighs_h) || return false
        all(ngh -> zero2one(ngh[1]) == ngh[2], zip(neighs_g, neighs_h)) || return false
    end

    nv(g) == nv(h) && return true
    for i in (m + 1):nv(g)
        isempty(_fadj_0based(g, i)) || return false
    end
    for i in (m + 1):nv(h)
        isempty(Graphs.SimpleGraphs.fadj(h, i)) || return false
    end
    return true
end
Base.:(==)(e1::SimpleEdgeIter{<:Graphs.SimpleGraphs.AbstractSimpleGraph}, e2::SimpleEdgeIter{<:SparseNautyGraph}) = e2 == e1
function Base.:(==)(e1::SimpleEdgeIter{<:DenseNautyGraph}, e2::SimpleEdgeIter{<:SparseNautyGraph})
    g = e1.g
    h = e2.g
    ne(g) == ne(h) || return false
    is_directed(g) == is_directed(h) || return false

    m = min(nv(g), nv(h))
    for i in 1:m
        neighs_g = outneighbors(g, i)
        neighs_h = _fadj_0based(h, i)
        length(neighs_g) == length(neighs_h) || return false
        all(ngh -> ngh[1] == zero2one(ngh[2]), zip(neighs_g, neighs_h)) || return false
    end
    nv(g) == nv(h) && return true

    all(iszero, @view g.graphset[m+1:end, :]) || return false
    is_directed(g) || all(iszero, @view g.graphset[1:m, m+1:end]) || return false

    for i in (m + 1):nv(h)
        isempty(_fadj_0based(h, i)) || return false
    end
    return true
end
Base.:(==)(e1::SimpleEdgeIter{<:SparseNautyGraph}, e2::SimpleEdgeIter{<:DenseNautyGraph}) = e2 == e1
function Base.hash(edgeiter::SimpleEdgeIter{<:SparseNautyGraph}, h::UInt=zero(UInt))
    for edge in edgeiter
        h = hash(edge, h)
    end
    return h
end

Graphs.is_directed(::SparseNautyGraph{D}) where {D} = D
Graphs.is_directed(::Type{SparseNautyGraph{D}}) where {D} = D

function trim_edgelist!(g::SparseNautyGraph)
    excess_length = 0

    for i in Iterators.Reverse(g.e)
        i != NONEIGHBOR && break
        excess_length += 1
    end
    resize!(g.e, length(g.e) - excess_length)
    g._freeslot = min(g._freeslot, length(g.e) + 1)
    return excess_length
end

function Graphs.add_edge!(g::SparseNautyGraph, e::Edge)
    has_vertex(g, e.src) && has_vertex(g, e.dst) || return false
    has_edge(g, e.src, e.dst) && return false # TODO this checks has_vertex again

    _add_directed_edge!(g, e.src, e.dst)
    if !is_directed(g) && e.src != e.dst
        _add_directed_edge!(g, e.dst, e.src)
    end
    g.iscanon = false
    return true
end
function _add_directed_edge!(g::SparseNautyGraph, i::Integer, j::Integer)
    idx = Int(zero2one(g.v[i] + g.d[i]))
    isfree = idx in eachindex(g.e) && g.e[idx] == NONEIGHBOR

    # A vertex without neighbors has no neighborlist, so a free entry is needed to start one. In this case,
    # `g.v[i]` can have any value (for example after `blockdiag`), so the decision is based on the degree.
    if iszero(g.d[i]) && !isfree
        # `_freeslot` is a lower bound for the position of the first free entry. It avoids a search through the
        # whole edge list for every new vertex when a graph is constructed edge by edge.
        freeidx = findnext(==(NONEIGHBOR), g.e, min(g._freeslot, length(g.e) + 1))
        # If there is no free spot, we will append at the end
        idx = isnothing(freeidx) ? length(g.e) + 1 : freeidx
        g.v[i] = one2zero(idx)
        isfree = !isnothing(freeidx)
        g._freeslot = idx + 1
    end

    # If there is a free spot at the end of the list, append j
    if isfree
        g.e[idx] = one2zero(j)
    # otherwise insert j and shift the other indices
    else
        insert!(g.e, idx, one2zero(j))
        for k in eachindex(g.v)
            k == i && continue
            g.v[k] = ifelse(g.v[k] >= one2zero(idx), g.v[k] + 1, g.v[k])
        end
        # @views @. g.v[1:end != i] = ifelse(g.v[1:end != i] >= one2zero(idx), zero2one(g.v[1:end != i]), g.v[1:end != i])
    end
    g.d[i] += 1
    g.nde += 1
    i == j && (g._nloops += 1)
    _siftlast!(g, i)
    return true
end

# Move the entry that was just added to the neighborlist of `i` to its sorted position. The lists are kept
# sorted so that reading a graph does not have to sort them, which would modify the graph and make concurrent
# reads unsafe. If the neighbors are added in increasing order, as the constructors do, no entry is moved.
@inline function _siftlast!(g::SparseNautyGraph, i::Integer)
    firstpos = Int(zero2one(g.v[i]))
    pos = firstpos + Int(g.d[i]) - 1
    neighbor = g.e[pos]
    while pos > firstpos && g.e[pos - 1] > neighbor
        g.e[pos] = g.e[pos - 1]
        pos -= 1
    end
    g.e[pos] = neighbor
    return
end
function Graphs.rem_edge!(g::SparseNautyGraph, e::Edge)
    has_vertex(g, e.src) && has_vertex(g, e.dst) || return false
    # the removal searches for the edge itself, so no separate `has_edge` call is needed
    _rem_directed_edge!(g, e.src, e.dst) || return false
    if !is_directed(g) && e.src != e.dst
        _rem_directed_edge!(g, e.dst, e.src)
    end
    g.iscanon = false
    return true
end
function _rem_directed_edge!(g::SparseNautyGraph, i::Integer, j::Integer)
    vlast = Int(g.v[i]) + Int(g.d[i])
    target = one2zero(Cint(j))
    # the list is sorted, so the search can stop at the first larger neighbor
    pos = Int(g.v[i]) + 1
    while pos <= vlast && g.e[pos] < target
        pos += 1
    end
    (pos <= vlast && g.e[pos] == target) || return false

    # The later entries are moved forward by one, which keeps the list sorted.
    while pos < vlast
        g.e[pos] = g.e[pos + 1]
        pos += 1
    end
    g.e[vlast] = NONEIGHBOR
    g._freeslot = min(g._freeslot, vlast)
    g.d[i] -= 1
    g.nde -= 1
    i == j && (g._nloops -= 1)
    g.iscanon = false
    return true
end

function Graphs.add_vertices!(g::SparseNautyGraph, n::Integer; vertex_labels=0)
    vertex_labels isa Number || n != length(vertex_labels) && throw(ArgumentError("Incompatible length: trying to add `n=$n` vertices, but`vertex_labels` has length $(length(vertex_labels))."))

    nold = g.nv
    nnew = nold + n
    resize!(g.v, nnew)
    resize!(g.d, nnew)
    resize!(g._labels, nnew)

    g.v[nold+1:end] .= 0
    g.d[nold+1:end] .= 0
    g._labels[nold+1:end] .= vertex_labels

    g.nv = nnew
    g.iscanon = false
    return n
end
Graphs.add_vertex!(g::SparseNautyGraph; vertex_label::Integer=0) = Graphs.add_vertices!(g, 1; vertex_labels=vertex_label) > 0
Graphs.add_vertices!(g::SparseNautyGraph; vertex_labels=0) = Graphs.add_vertices!(g, length(vertex_labels); vertex_labels)

"""
    rem_vertices!(g::SparseNautyGraph, inds; compactify=false, buffer=Vector{Cint}(undef, nv(g)))

Remove the vertices `inds` from `g`. `inds` must be sorted in increasing order and must not contain duplicates.
Return `false` if any of `inds` is not a vertex of `g`, and `true` otherwise.

# Keyword arguments
- `compactify`: if `true`, rebuild the edge list of `g` so that it contains no unused entries.
  By default, the entries freed by the removal stay allocated and are reused when edges are added.
- `buffer`: working memory with at least `nv(g)` entries, which is resized if it is too short.
  Pass a preallocated vector to avoid an allocation in repeated calls.
"""
function Graphs.rem_vertices!(g::SparseNautyGraph, inds; compactify=false, buffer=Vector{Cint}(undef, nv(g)))
    isempty(inds) && return true
    all(i->has_vertex(g, i), inds) || return false
    # the indices are checked before the graph is modified, so that an error leaves it unchanged
    issorted(inds, lt=<=) || throw(ArgumentError("indices must be unique and sorted"))

    # `remap[v]` is the new index of old vertex `v`, or zero if `v` is removed. The loop writes every entry, so a
    # reused buffer does not have to be cleared.
    remap = buffer
    length(remap) < g.nv && resize!(remap, g.nv)
    nkept = 0
    removal = iterate(inds)
    for v in Base.OneTo(g.nv)
        if !isnothing(removal) && first(removal) == v
            remap[v] = 0
            removal = iterate(inds, last(removal))
        else
            nkept += 1
            remap[v] = nkept
        end
    end

    # Both modes keep the same neighbors in the same order. With `compactify`, the remaining lists are appended
    # to a new edge list, and otherwise each list is written back to its own position. In both cases, the write
    # position never passes the read position.
    edgelist = compactify ? Vector{Cint}(undef, g.nde) : g.e
    written = 0
    loops = 0
    for v in Base.OneTo(g.nv)
        offset, olddegree = Int(g.v[v]), Int(g.d[v])
        kept = remap[v]
        target = compactify ? written : offset

        degree = 0
        if !iszero(kept)
            for pos in (offset + 1):(offset + olddegree)
                neighbor = remap[zero2one(g.e[pos])]
                iszero(neighbor) && continue
                degree += 1
                edgelist[target + degree] = one2zero(neighbor)
                neighbor == kept && (loops += 1)
            end
            # `kept <= v`, so this only overwrites entries that have already been read
            g.v[kept] = target
            g.d[kept] = degree
            written += degree
        end

        if !compactify && olddegree > degree
            # a removed vertex frees its whole list, and a remaining vertex frees the entries of its removed neighbors
            for pos in (offset + degree + 1):(offset + olddegree)
                g.e[pos] = NONEIGHBOR
            end
            g._freeslot = min(g._freeslot, offset + degree + 1)
        end
    end

    if compactify
        resize!(edgelist, written)
        g.e = edgelist
        g._freeslot = written + 1
    end
    resize!(g.v, nkept)
    resize!(g.d, nkept)
    deleteat!(g._labels, inds)

    g.nv = nkept
    g.nde = written
    g._nloops = loops
    g.iscanon = false
    return true
end

"""
    rem_vertex!(g::SparseNautyGraph, i::Integer; compactify=false, buffer=Vector{Cint}(undef, nv(g)))

Remove vertex `i` from `g`. Return `false` if `i` is not a vertex of `g`, and `true` otherwise.

See [`rem_vertices!`](@ref) for a description of the keyword arguments.
"""
Graphs.rem_vertex!(g::SparseNautyGraph, i::Integer; kwargs...) = rem_vertices!(g, i:i; kwargs...)

function Graphs.blockdiag(g::SparseNautyGraph{D1}, h::SparseNautyGraph{D2}) where {D1,D2}
    nv = g.nv + h.nv
    nde = g.nde + h.nde
    v = [g.v; h.v .+ length(g.e)]
    d = [g.d; h.d]
    # the free entries of `h` have to stay free, so `NONEIGHBOR` is not shifted by the number of vertices of `g`
    e = Vector{Cint}(undef, length(g.e) + length(h.e))
    copyto!(e, g.e)
    for (k, neighbor) in enumerate(h.e)
        e[length(g.e) + k] = ifelse(neighbor == NONEIGHBOR, neighbor, neighbor + Cint(g.nv))
    end
    labels = [g._labels; h._labels]
    iscanon = false

    D = D1 || D2
    # `g.e` is copied without changes, so the first free entry of the result is the first free entry of `g`
    return SparseNautyGraph{D}(nv, nde, v, d, e, labels, iscanon, g._freeslot, g._nloops + h._nloops)
end