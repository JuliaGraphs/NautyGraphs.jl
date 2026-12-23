# NautyGraphs.jl

[![Documentation stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://juliagraphs.org/NautyGraphs.jl/stable/)
[![Documentation dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://juliagraphs.org/NautyGraphs.jl/dev/)
[![Build Status](https://github.com/mxhbl/NautyGraphs.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/mxhbl/NautyGraphs.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![codecov](https://codecov.io/github/JuliaGraphs/NautyGraphs.jl/graph/badge.svg?token=5MpCm5yPjw)](https://codecov.io/github/JuliaGraphs/NautyGraphs.jl)

NautyGraphs.jl is a Julia interface to the popular graph isomorphism tool [_nauty_](https://pallini.di.uniroma1.it/) by Brendan McKay. It allows for efficient isomorphism checking, canonical labeling, and hashing of vertex-labeled graphs. In addition, NautyGraphs.jl is fully compatible with the [Graphs.jl](https://github.com/JuliaGraphs/Graphs.jl) API. This makes it easy to create or modify graphs through familiar syntax, and allows NautyGraphs to work with a large library of graph algorithms.
**Warning**: NautyGraphs.jl currently does not work on Windows.
## Installation
To install NautyGraphs.jl from the Julia REPL, press `]` to enter Pkg mode, and then run
```
pkg> add NautyGraphs
```
## Basic Usage
NautyGraphs.jl defines the `NautyGraph` or `NautyDiGraph` graph formats, which can be constructed and modified in the same way as regular `Graphs` from Graphs.jl:
```julia
using NautyGraphs

A = [0 1 0 0;
     1 0 1 1;
     0 1 0 1;
     0 1 1 0]
g = NautyGraph(A)

h = NautyGraph(4)
for edge in [Edge(2, 4), Edge(4, 1), Edge(4, 3), Edge(1, 3)]
  add_edge!(h, edge)
end
```
Internally, a `NautyGraph` is represented as by its adjacency matrix in a memory-efficient format, and it can be passed directly to _nauty_ without any conversion.
To check whether two graphs are isomorphic, use `is_isomorphic` or `≃` (`\simeq`):
```julia-repl
julia> g == h
false

julia> g ≃ h
true
```
Use `canonize!(g)` to reorder `g` into canonical order. `canonize!(g)` also returns the permutation needed to canonize `g`:
```julia-repl
julia> canonize!(g)
4-element Vector{Int64}:
 1
 3
 4
 2

julia> canonize!(h)
4-element Vector{Int64}:
 2
 1
 3
 4

julia> g == h
true
```

A sparse graph format is also available via `SpNautyGraph`.

## Automorphism groups
Use `automorphism_group(g)` to compute the automorphism group of a graph.
The result can be queried with `order`, `orbits` and `generators`:
```julia-repl
julia> path = NautyGraph([0 1 0 0; 1 0 1 0; 0 1 0 1; 0 0 1 0]);

julia> autg = automorphism_group(path)
AutomorphismGroup
  order       2
  vertices    4
  orbits      2
  generators  1

julia> generators(autg)
1-element Vector{Vector{Int64}}:
 [4, 3, 2, 1]
```

## See also
- [_nauty_ & _traces_](https://pallini.di.uniroma1.it/)
- [Nauty.jl](https://github.com/bovine3dom/Nauty.jl)
- [NautyTraces.jl](https://github.com/laurentbartholdi/NautyTraces.jl)
- [Graphs.jl](https://github.com/JuliaGraphs/Graphs.jl)
