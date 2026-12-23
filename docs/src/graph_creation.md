# Creating and modifying Graphs
NautyGraphs.jl defines the `NautyGraph` or `NautyDiGraph` graph formats, which can be created and modified following the Graphs.jl API.
Under the hood, a `NautyGraph` is represented by an adjacency matrix, following the format specified by _nauty_[^1]. Because `NautyGraph`s
are intrinsically compatible with _nauty_, performing isomorphism checks or graph canonization can be done without any conversion overhead.

### Creating `NautyGraphs`
`NautyGraphs` and `NautyDiGraphs` can be created in the same way as graphs from `Graphs.jl`.  As an example, here are three different ways to define the same graph:

```jldoctest default; output=false
using NautyGraphs

A = [0 1 0 0;
     1 0 1 1;
     0 1 0 1;
     0 1 1 0]

g1 = NautyGraph(A)

edges = [Edge(1, 2), Edge(2, 3), Edge(2, 4), Edge(3, 4)]

g2 = NautyGraph(4)
for e in edges
  add_edge!(g2, e)
end

g3 = NautyGraph(edges)

g1 == g2 == g3 # true

# output
true
```
### Sparse nauty graphs
In addition to the standard, dense `NautyGraph` format, `NautyGraphs` also supports the sparse `SpNautyGraph` and `SpNautyDiGraph` representations. These sparse representation behave in exactly the same way as dense `NautyGraph`s and `NautyDiGraph`s, but they store the underyling graph information as a sparse adjacency list. This can lead to faster isomorphism checks for graphs with few edges. However, the memory layout of `SpNautyGraph` can be inefficient, especially if they are modified repeatedly. In some cases, it may be more efficient to operate on regular `Graph`s from `Graphs.jl` and only convert to a `SpNautyGraph` before `nauty` is called.

### Setting vertex labels

There is one difference to `Graphs.jl`, in that `NautyGraph`s are inherently __labeled__, meaning that every vertex carries and integer label.
If labels are not explicitly provided, they are set to zero. Here is an example that sets vertex labels during graph creation:

```jldoctest default
julia> g4 = NautyGraph(edges; vertex_labels=[4, 3, 2, 1])
{4, 4} undirected NautyGraph
```

After graph creation, vertex labels can be accessed and modified using
```jldoctest default
julia> labels(g4)
4-element Vector{Int64}:
 4
 3
 2
 1

julia> label(g4, 2) # returns the second vertex label
3

julia> setlabel!(g4, 1, 20) # sets the first label == 20
20

julia> setlabels!(g4, [1, 2, 3, 4])
4-element Vector{Int64}:
 1
 2
 3
 4
```

### Adding or removing vertices and edges
Modify a graph after creation can also be done using Graphs.jl functions. Here is a quick example:
```jldoctest default; output=false

g5 = NautyDiGraph(4; vertex_labels=[0, 5, 20, 8])

add_edge!(g5, 1, 2)
add_edge!(g5, Edge(3, 4))

# Vertex labels here are optional, the default is zero.
add_vertex!(g5; vertex_label=42) # note the singular "vertex_label"
add_vertices!(g5, 3; vertex_labels=[7, 7, 7]) # note the plural "vertex_labels"

rem_edge!(g5, Edge(1, 2))
rem_edge!(g5, 3, 4)

rem_vertex!(g5, 8) # removes vertex 8
rem_vertices!(g5, [1, 3, 5]) # removes vertices 1, 3, and 5

# output
true
```

### Releasing memory after removing vertices
By default, removing vertices does not release the memory that the graph has allocated.
A sparse graph keeps the unused entries of its edge list.
A dense graph stores each row of the adjacency matrix in a fixed number of machine words, and this number is not reduced when vertices are removed.
If the graph grows again later, this memory is reused and no new allocation is needed.

To release the unused memory, pass `compactify=true`.
This is useful if the graph is not expected to grow again:
```jldoctest default; output=false

g6 = NautyGraph(200)
rem_vertices!(g6, collect(51:200); compactify=true)

# output
true
```

The cost of keeping the unused memory depends on the graph format.
For a sparse graph, the unused entries of the edge list are never read, so keeping them has almost no effect on performance.
For a dense graph, the unused words are passed to _nauty_ in every canonization and every hash computation.
Using `compactify=true` is therefore recommended if many vertices are removed from a dense graph.

Removing vertices from a sparse graph additionally requires working memory with one entry per vertex.
By default, this memory is allocated in every call.
To avoid the allocation in repeated calls, pass a preallocated vector as the `buffer` keyword argument.

!!! note "Thread safety"
    Functions that do not modify a graph can be called on the same graph from several tasks at the same time.
    This includes hashing, comparison, iteration over the edges, and the canonization functions that return a result without modifying the graph, such as [`canonical_id`](@ref) and [`canonical_permutation`](@ref).

    Functions that modify a graph, such as [`canonize!`](@ref), [`setlabels!`](@ref) and the functions described on this page, must not be called while another task accesses the same graph.
    A `NautyBuffer` must also be used by only one task at a time.

### Edge labeled graphs
NautyGraphs.jl does not support edge labels. However, it is possible to manually represent any edge-labeled graph as a (larger)
vertex labeled graph. See, for example, Section 14 of the [nauty manual](https://pallini.di.uniroma1.it/Guide.html) for more information.

[^1]: If you are interested in the details of the low-level graph representation, check out the [nauty manual](https://pallini.di.uniroma1.it/Guide.html).