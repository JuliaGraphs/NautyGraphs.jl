# Graph automorphism groups

An automorphism of a graph is a permutation of its vertices that maps the graph onto itself, which means that it preserves the edges and the vertex labels.
The automorphisms of a graph form a group, which is called the automorphism group of the graph.

Use `automorphism_group(g)` to compute the [`AutomorphismGroup`](@ref) of a graph.
The result contains the [`order`](@ref) of the group, its vertex [`orbits`](@ref) and a set of [`generators`](@ref).

```jldoctest groups
julia> using NautyGraphs, Graphs

julia> g = NautyGraph(smallgraph(:petersen));

julia> autg = automorphism_group(g)
AutomorphismGroup
  order       120
  vertices    10
  orbits      1
  generators  4

julia> order(autg)
120

julia> orbit_partition(autg)
1-element Vector{Vector{Int64}}:
 [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
```

Every generator is a permutation `p` that maps vertex `i` to vertex `p[i]`.
All automorphisms of the graph are products of the generators, so the number of generators is usually much smaller than the order of the group.

The identity is an element of every automorphism group, and it is never included in the generators.
For a graph that has no other automorphism, the set of generators is therefore empty:

```jldoctest groups
julia> frucht = automorphism_group(NautyGraph(smallgraph(:frucht)))
AutomorphismGroup
  order       1
  vertices    12
  orbits      12
  generators  0

julia> generators(frucht)
Vector{Int64}[]
```

Two vertices are in the same orbit if an automorphism maps one of them to the other.
`orbits(autg)` assigns to every vertex the smallest vertex of its orbit, so two vertices are in the same orbit if and only if they have the same value.
`orbit_partition(autg)` returns the same information as one vector of vertices per orbit.

## Computing only parts of the group

`automorphism_group` computes the exact order, the orbits and the generators.
If only some of these are needed, call [`nauty`](@ref) directly and request the required parts with keyword arguments.
`nauty` also returns the canonical permutation:

```jldoctest groups
julia> canonperm, autg = nauty(g; generators=true);

julia> order(autg)
120.0
```

The orbits and an approximate order are available after every run of nauty at no additional cost.
The generators and the exact order require callbacks from nauty into Julia, and they are only computed on request:

| keyword | result | additional cost |
| --- | --- | --- |
| none | orbits, `order` as a `Float64` | none |
| `generators=true` | the generators | one callback per generator |
| `exact_order=true` | `order` as an exact `BigInt` | one callback per level of the search tree |
| `canonize=true` | `g` is canonized in-place | the group is converted to the new vertex numbering |

Without `exact_order=true`, `order(autg)` is a `Float64`.
It is exact only for orders below about `10^10`, has a relative error of about `1e-16` for larger orders, and is `Inf` for orders above about `10^308`.
Request the exact order if the result is used in an exact computation, for example if a count is divided by the order of the group.

!!! warning "`canonize=true` changes the vertex numbering of the group"

    nauty reports the automorphism group in the vertex numbering of the input graph.
    With `canonize=true`, the vertices of `g` are renumbered, and the returned orbits and generators are converted to the new numbering.
    They do not refer to the numbering of `g` before the call.

## Further computations with the group

NautyGraphs.jl only provides the properties of the automorphism group that nauty reports.
For other computations, such as enumerating the elements, testing membership or computing stabilizer chains, pass the generators to a package for computational group theory:

```julia
using PermutationGroups
group = PermGroup([Perm(p) for p in generators(autg)])
```
