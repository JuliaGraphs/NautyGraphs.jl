# Graph isomorphisms and canonization
The graph isomorphism problem is determining whether two different-looking graphs can be made identical by relabeling their vertices. If such a relabeling exists, the two graphs are said to be _isomorphic_ to each other, and for many purposes can be thought of as essentially the same graph. Determining if two graphs are isomorphic is a challenging problem, and no universally fast algorithm exists. However, in practice, checking for isomorphism is often efficient, particularly for smaller graphs. 

The purpose of NautyGraphs.jl is to make isomorphsim checking fast and convenient from within Julia and the Graphs.jl ecosystem. For this, NautyGraphs.jl provides convenient access to [_nauty_](https://pallini.di.uniroma1.it), one of the most established libraries for graph isomorphism and canonization.

## Graph canonization
The _nauty_ library actually does not solve the graph isomorphsim problem directly, but instead solves a related, but more general, problem called __graph canonization__: Given any graph, nauty can compute its _canonical form_, which is a special relabeling (permutation) of the graph's vertices. What makes the canonical form special is that __any isomorphic graphs have the same canonical form__. This means that the isomorphism check between two graphs becomes a simple equality check between their canonical forms.

To see what this looks like in practice, let's first construct two unequal, but isomorphic graphs:
```jldoctest isomorph
using NautyGraphs
g1 = NautyGraph([Edge(1, 2), Edge(2, 3), Edge(2, 4), Edge(3, 4)])
g2 = g1[[3, 2, 4, 1]] # permute the vertices of g1

g1 == g2

# output
false
```
We can now canonize both graphs using the `canonize!` function. This will canonize the graphs in-place and return the permutation that was applied (this is useful if external graph metadata needs to be kept in sync).
```jldoctest isomorph
julia> canonize!(g1)
4-element Vector{Int64}:
 1
 3
 4
 2

julia> canonize!(g2)
4-element Vector{Int64}:
 4
 1
 3
 2
```

Now that both graphs are in canonical form, we can verify that the graphs are indeed isomorphic by checking them for equality:
```jldoctest isomorph
g1 == g2
# output
true
```

Besides `canonize!`, NautyGraphs.jl also provides some more utility functions for canonization, see the API for more details.

## Graph isomorphism
In many cases, we are not interested in the canonical form of a graph, but only want to determine if two graphs are isomorphic. NautyGraph.jl provides the `is_isomorphic` function (infix version: `≃`, `\simeq`) that checks for isomorphism by comparing canonical forms, without modifying the input graphs:
```jldoctest isomorph
g3 = NautyGraph([Edge(1, 5), Edge(3, 4), Edge(4, 1), Edge(2, 1)])
g4 = g3[[3, 2, 4, 1, 5]] # permute the vertices of g3

g3 == g4, g3 ≃ g4

# output
(false, true)
```

## Filtering graphs by isomorphism class
A common situation is removing isomorphic graphs from a collection. In principle, this could be done by iteratively comparing all pairs of graphs for isomorphism, but this is slow and inefficient ($O(n^2)$). By combining graph canonization with a simple hash table, we can speed this up dramatically (make it $O(n)$).
In practice, all we need to do is canonize all graphs we want to filter, and them push them to a `Set`, as in this example:

```jldoctest isomorph
gs = [NautyGraph(5), NautyGraph(5), NautyGraph(6)]
add_edge!(gs[1], 1, 2)
add_edge!(gs[2], 2, 3)
# gs[1] and gs[2] are isomorphic!

foreach(canonize!, gs)

s = Set(gs)

n_nonisomorphic = length(s)
# output
2
```

The resulting `Set` will then only contain one graph per isomorphism class.

## Graph hashing & canonical ID
Under the hood, the `Set`-based approach described above determines isomorphisms by compared the __hashes__ of the 
canonized graphs, and falling back to equality checks if a hash collision is found. When doing this manually, great care is needed, because using `Base.hash` for graph hashing is __not crpytographically__ secure. In fact, once more than a few thousand graphs are to be compared, __hash collisions should be expected!__

If you want to compare graph hashes without checking for collisions, it is strongly recommended to hash graphs using the `canonical_id` function, with returns the first 128 bits of
the cryptographically secure SHA256 hash algorithm. This should provide sufficient collision resistance for most applications.
However, note that the output of`canonical_id` depends on the type of the input graph, meaning that `canonical_id(g1::NautyGraph)` will not be equal to `canonical_id(g2::SpNautyGraph)`, even if `g1` and `g2` are isomorphic to each other. If required, you need to manually convert the graphs to the same type.

## Reusing memory for many graphs
Every function that runs nauty needs working memory for the arrays that nauty operates on and for the canonical graph.
By default, this memory is allocated in every call.
If many graphs are processed, these allocations can be avoided with a [`NautyBuffer`](@ref), which is passed as the `buffer` keyword argument.
A buffer is resized automatically, so the same buffer can be used for graphs with different numbers of vertices, as long as they have the same type:

```jldoctest isomorph
julia> graphs = [NautyGraph([Edge(1, 2), Edge(2, 3), Edge(3, k)]) for k in 4:9];

julia> buffer = NautyBuffer(first(graphs));

julia> ids = [canonical_id(g; buffer) for g in graphs];

julia> ids == [canonical_id(g) for g in graphs]
true
```

`canonize!`, `canonical`, `canonical_permutation`, `nauty` and `automorphism_group` accept a `buffer` in the same way.
`is_isomorphic` runs nauty on two graphs, and it therefore takes two buffers as the `buffers` keyword argument.

!!! warning "A buffer is overwritten by every call"

    Every call overwrites the contents of the buffer.
    A buffer must therefore not be used by several tasks at the same time, and the two buffers that are passed to `is_isomorphic` must be different.
    The results that a function returns are copies, which stay valid when the buffer is used again.

With a buffer, these functions still allocate the results that they return.
[`NautyGraphs.run!`](@ref) runs nauty without allocating memory and returns a [`NautyGraphs.NautyResult`](@ref), which refers to the results in the buffer.
They are read with `canonical_permutation(result)`, `order(result)` and `orbits(result)`, which return the stored results and not copies.
The results are only valid until the buffer is used again.
After that, these functions throw an error for the old `NautyResult`.
`run!` and `NautyResult` are not exported.

## Running nauty with different options
By default, all functions on this page run _nauty_ with the same options.
Some options affect how fast nauty runs for certain graphs, so it can be useful to change them.
For example, nauty can be faster for undirected graphs without loops if `digraph_or_loops` is disabled.

To change the options, construct [`NautyOptions`](@ref NautyGraphs.NautyOptions) and pass them as the `options` keyword argument.
`canonize!`, `canonical`, `canonical_permutation`, `canonical_id`, `is_isomorphic` and `automorphism_group` accept this argument:

```jldoctest isomorph
julia> options = NautyGraphs.NautyOptions(g3; digraph_or_loops=false);

julia> is_isomorphic(g3, g4; options)
true

julia> canonical_id(g3; options) == canonical_id(g4; options)
true
```

Options that are constructed with `NautyOptions(g)` can be used for all graphs that have the same type as `g`.

!!! warning "Use the same options for all graphs that are compared"

    Most options change the canonical form of a graph.
    Canonical forms and canonical ids are therefore only comparable if they were computed with the same options.
    In particular, a graph that was canonized with `canonize!(g; options)` must not be compared to a graph that was canonized with other options.

!!! note "Canonical forms for non-default options are not remembered"

    A graph that was canonized with the default options is marked as canonical.
    Later calls of `canonize!`, `canonical_id` or `is_isomorphic` on this graph then do not need to run nauty again.
    This mark only exists for the default options.
    With options that change the canonical form, every call runs nauty, even if the graph was canonized with the same options before.
    To avoid repeated runs in this case, canonize every graph once with `canonize!(g; options)` and compare the results with `==`, or store their canonical ids.
