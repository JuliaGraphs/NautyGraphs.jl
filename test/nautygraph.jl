function vertexedge_test(g, ng, spng; edge_equal, vertex_equal)
    # test whether attributes of ng and spng are equal to each other, and either equal or unequal to g
    edge_comp = edge_equal ? Base.:(==) : Base.:(!=)
    @test edge_comp(edges(g), edges(ng))
    @test edge_comp(edges(g), edges(spng))
    @test edge_comp(collect(edges(g)), collect(edges(ng)))
    @test edge_comp(collect(edges(g)), collect(edges(spng)))
    @test edge_comp(ne(g), ne(ng))
    @test edge_comp(ne(g), ne(spng))
    @test edges(ng) == edges(spng)

    vert_comp = vertex_equal ? Base.:(==) : Base.:(!=)
    @test vert_comp(vertices(g), vertices(ng))
    @test vert_comp(vertices(g), vertices(spng))
    @test vert_comp(nv(g), nv(ng))
    @test vert_comp(nv(g), nv(spng))
    @test vertices(ng) == vertices(spng)

    adj_equal = edge_equal && vertex_equal
    adj_comp = adj_equal ? Base.:(==) : Base.:(!=)
    @test adj_comp(adjacency_matrix(g), adjacency_matrix(ng))
    @test adj_comp(adjacency_matrix(g), adjacency_matrix(spng))
    @test adjacency_matrix(ng) == adjacency_matrix(spng)
    return
end

function testgraphcollection(gdata; directed=nothing, wt=UInt)
    if isnothing(directed)
        return Iterators.flatten((((Graph(A), NautyGraph{wt}(A), SpNautyGraph(A)) for A in gdata), 
                                  ((DiGraph(A), NautyDiGraph{wt}(A), SpNautyDiGraph(A)) for A in gdata)))
    elseif directed
        return ((DiGraph(A), NautyDiGraph{wt}(A), SpNautyDiGraph(A)) for A in gdata)
    else
        return ((Graph(A), NautyGraph{wt}(A), SpNautyGraph(A)) for A in gdata)
    end
end

@testset verbose=true "nautygraph" begin
    @testset "loops" begin
        A0 = [1 0 0; 0 0 0; 0 0 0]
        A1 = [1 0 0; 0 1 0; 0 0 0]

        for (g, ng, spng) in (testgraphcollection([A0]; directed=false)..., testgraphcollection([A1]; directed=true)...)
            vertexedge_test(g, ng, spng; edge_equal=true, vertex_equal=true)

            add_edge!(g, 1, 2)
            vertexedge_test(g, ng, spng; edge_equal=false, vertex_equal=true)

            add_edge!(ng, 1, 2)
            add_edge!(spng, 1, 2)
            vertexedge_test(g, ng, spng; edge_equal=true, vertex_equal=true)

            rem_vertex!(g, 3)
            vertexedge_test(g, ng, spng; edge_equal=true, vertex_equal=false)

            rem_vertex!(ng, 3)
            rem_vertex!(spng, 3)
            vertexedge_test(g, ng, spng; edge_equal=true, vertex_equal=true)

            rem_edge!(g, 1, 2)
            vertexedge_test(g, ng, spng; edge_equal=false, vertex_equal=true)

            rem_edge!(ng, 1, 2)
            rem_edge!(spng, 1, 2)
            vertexedge_test(g, ng, spng; edge_equal=true, vertex_equal=true)
        end
    end

    @testset "empty" begin
        for (_, ng, spng) in testgraphcollection([0])
            ng = NautyGraph(0)
            spng = SpNautyGraph(0)
            @test nv(ng) == 0
            @test ne(ng) == 0
            @test nv(spng) == 0
            @test ne(spng) == 0
            
            empty_edges_g = collect(edges(ng))
            @test isempty(empty_edges_g)
            @test eltype(empty_edges_g) == Graphs.SimpleGraphs.SimpleGraphEdge{Int}

            empty_edges_spng = collect(edges(spng))
            @test isempty(empty_edges_spng)
            @test eltype(empty_edges_spng) == Graphs.SimpleGraphs.SimpleGraphEdge{Int}

            @test empty_edges_g == empty_edges_spng
        end
    end

    @testset "membership" begin
        g0 = erdos_renyi(70, 100; rng=rng)
        ng = NautyGraph(g0)
        ngd = NautyDiGraph(g0)
        spng = SpNautyGraph(g0)
        spngd = SpNautyDiGraph(g0)

        @test ngd.graphset == ng.graphset
        @test ngd.graphset == ng.graphset

        @test nv(ng) == nv(spng) == 70
        @test ne(ng) == ne(spng) == 100
        @test vertices(ng) == vertices(spng) == Base.OneTo(70)

        @test nv(ngd) == nv(spngd) == 70
        @test ne(ngd) == ne(spngd) == 200
        @test vertices(ngd) == vertices(spngd) == Base.OneTo(70)

        for edge in edges(ng)
            @test has_edge(ng, edge)
        end
        for edge in edges(ngd)
            @test has_edge(ngd, edge)
        end
        for edge in edges(spng)
            @test has_edge(spng, edge)
        end
        for edge in edges(spngd)
            @test has_edge(spngd, edge)
        end
        for edge in edges(g0)
            @test has_edge(ng, edge)
            @test has_edge(spng, edge)
        end
        for vertex in vertices(g0)
            @test has_vertex(ng, vertex)
            @test has_vertex(spng, vertex)
            @test has_vertex(ngd, vertex)
            @test has_vertex(spngd, vertex)
        end

        @test has_edge(ng, 1, 71) == false
        @test has_edge(ng, 75, 5) == false
        @test has_edge(ngd, 1, 71) == false
        @test has_edge(ngd, 75, 5) == false

        @test has_edge(spng, 1, 71) == false
        @test has_edge(spng, 75, 5) == false
        @test has_edge(spngd, 1, 71) == false
        @test has_edge(spngd, 75, 5) == false

        @test !has_vertex(ng, 0)
        @test !has_vertex(spng, 0)
        @test !has_vertex(ngd, 0)
        @test !has_vertex(spngd, 0)

        @test !has_vertex(ng, -5)
        @test !has_vertex(spng, -5)
        @test !has_vertex(ngd, -5)
        @test !has_vertex(spngd, -5)

        @test !has_vertex(ng, 71)
        @test !has_vertex(spng, 71)
        @test !has_vertex(ngd, 71)
        @test !has_vertex(spngd, 71)
    end

    @testset "degrees" begin
        g0 = erdos_renyi(50, 200; rng=rng)
        ng = NautyGraph(g0)
        ngd = NautyDiGraph(g0)
        spng = SpNautyGraph(g0)
        spngd = SpNautyDiGraph(g0)

        for vertex in vertices(g0)
            @test outdegree(ng, vertex) == length(collect(outneighbors(ng, vertex)))
            @test indegree(ng, vertex) == length(collect(inneighbors(ng, vertex)))
        
            @test outdegree(spng, vertex) == length(collect(outneighbors(spng, vertex)))
            @test indegree(spng, vertex) == length(collect(inneighbors(spng, vertex)))

            @test outdegree(ngd, vertex) == length(collect(outneighbors(ngd, vertex)))
            @test indegree(ngd, vertex) == length(collect(inneighbors(ngd, vertex)))
        
            @test outdegree(spngd, vertex) == length(collect(outneighbors(spngd, vertex)))
            @test indegree(spngd, vertex) == length(collect(inneighbors(spngd, vertex)))
        end

        g = NautyDiGraph([Edge(1, 2), Edge(2, 3), Edge(2, 4)])
        @test outneighbors(g, 2) == [3, 4]
        @test outneighbors(g, 1) == [2]

        @test inneighbors(g, 2) == [1]
        @test inneighbors(g, 1) == []
    end

    @testset "equality" begin
        @test NautyGraph(0) == NautyGraph(0)
        @test NautyGraph(5) == NautyGraph(5)
        @test NautyDiGraph(0) == NautyDiGraph(0)
        @test NautyDiGraph(5) == NautyDiGraph(5)

        @test SpNautyGraph(0) == SpNautyGraph(0)
        @test SpNautyDiGraph(5) == SpNautyDiGraph(5)
        @test SpNautyDiGraph(0) == SpNautyDiGraph(0)
        @test SpNautyDiGraph(5) == SpNautyDiGraph(5)

        es = [Edge(1, 2), Edge(2, 3), Edge(2, 4)]
        g = NautyDiGraph(4)
        for e in es
            add_edge!(g, e)
        end

        k = NautyDiGraph(es)
        
        @test g == k

        setlabels!(g, [1, 2, 3, 4])
        setlabels!(k, [1, 2, 3, 4])

        @test g == k

        setlabels!(k, [1, 2, 3, 5])

        @test g != k

        add_edge!(g, 1, 4)

        @test g != k
    end

    @testset "invalid modifications" begin
        es = [Edge(1, 2), Edge(2, 3), Edge(2, 4)]

        for (_, ng, spng) in testgraphcollection([es]; directed=true)
            for g in (ng, spng)
                g2 = copy(g)

                @test add_edge!(g2, 2, 5) == false
                @test g2 == g

                @test add_edge!(copy(g), 1, 3) == true
                @test add_edge!(copy(g), 1, 2) == false

                @test rem_edge!(copy(g), 1, 3) == false
                @test rem_edge!(copy(g), 1, 2) == true
                @test rem_edge!(copy(g), Edge(1, 2)) == true

                @test add_vertices!(copy(g), 3; vertex_labels=[1, 2, 3]) == 3

                @test rem_vertex!(copy(g), 5) == false
            end
        end
    end

    @testset "labels" begin
        g1 = NautyDiGraph([Edge(1, 2), Edge(2, 3), Edge(2, 4)])
        @test labels(g1) == vcat([0, 0, 0, 0])

        g2 = copy(g1)
        @test setlabels!(g2, [1, 4, 5, 10]) ==[1, 4, 5, 10]
        @test labels(g2) == [1, 4, 5, 10]

        @test setlabel!(g2, 1, 99) == 99
        @test labels(g2) == [99, 4, 5, 10]

        g3 = copy(g2)
        @test labels(g3) == [99, 4, 5, 10]

        rem_vertices!(g3, [1, 3])
        @test labels(g3) == [4, 10]
        @test label(g3, 1) == 4

        ####

        gl1 = NautyGraph(3; vertex_labels=[1,2,3])
        gl2 = NautyGraph(3)        
        gl3 = NautyGraph(3)

        setlabels!(gl2, [1,2,3])
        foreach(1:3) do i
            setlabel!(gl3, i, i)
        end

        @test labels(gl1) == labels(gl2) == labels(gl3)
        @test label(gl1, 1) == label(gl2, 1)
        @test label(gl1, 2) == label(gl2, 2)

        gl4 = copy(gl1)
        add_edge!(gl4, 1, 2)
        gl4_id1 = canonical_id(gl4)
        setlabels!(gl4, [3, 4, 5])
        gl4_id2 = canonical_id(gl4)

        @test gl4_id1 != gl4_id2

        canonize!(gl4)
        @test NautyGraphs.iscanon(gl4)

        setlabels!(gl4, [3, 4, 5])
        @test !NautyGraphs.iscanon(gl4)

        canonize!(gl4)
        @test NautyGraphs.iscanon(gl4)

        setlabel!(gl4, 3, 3)
        @test !NautyGraphs.iscanon(gl4)

        gl5 = copy(gl1)
        add_edge!(gl5, 1, 2)
        gl5_id1 = canonical_id(gl5)
        setlabel!(gl5, 3, 6)
        gl5_id2 = canonical_id(gl5)
        
        @test gl5_id1 != gl5_id2

        gls1 = NautyGraph(; vertex_labels=[1, 2, 3, 4])
        gls2 = NautyGraph(4; vertex_labels=[1, 2, 3, 4])
        @test gls1 == gls2

        add_vertices!(gls1, 2; vertex_labels=[5, 6])
        add_vertices!(gls2; vertex_labels=[5, 6])

        @test gls1 == gls2

        glab = NautyGraph(5; vertex_labels=1:5)
        add_edge!(glab, 1, 2)
        add_edge!(glab, 1, 3)
        add_edge!(glab, 1, 4)
        add_edge!(glab, 1, 5)
        add_edge!(glab, 2, 5)

        gind1 = glab[[1, 5, 2]]
        @test labels(gind1) == [1, 5, 2]

        gind2 = glab[[Edge(1, 2), Edge(1, 4)]]
        @test labels(gind2) == [1, 2, 4]

        # memory aliasing
        for G in (NautyGraph, SpNautyGraph)
            labs = [1, 2, 3]
            g = G(; vertex_labels=labs)

            labs[2] = 99
            @test labels(g) == [1, 2, 3]

            setlabel!(g, 1, -50)
            @test labs == [1, 99, 3]

            labs2 = [4, 5, 6]
            setlabels!(g, labs2)
            @test labs == [1, 99, 3]

            labs2[1] = -100
            @test labels(g) == [4, 5, 6]
        end
    end

    @testset "copy" begin
        es = [Edge(1, 2), Edge(2, 1), Edge(2, 3), Edge(3, 2)]
        for (_, ng, spng) in testgraphcollection([es])
            for g in (ng, spng)
                h = typeof(g)(nv(g))

                copy!(h, g)
                if h isa DenseNautyGraph
                    @test h.graphset == g.graphset
                    @test h.graphset !== g.graphset

                    @test h.graphset.n == g.graphset.n
                    @test h.graphset.m == g.graphset.m
                elseif h isa SparseNautyGraph
                    @test h.v == g.v
                    @test h.v !== g.v
                    
                    @test h.e == g.e
                    @test h.e !== g.e

                    @test h.d == g.d
                    @test h.d !== g.d
                end

                @test ne(h) == ne(g)
                @test nv(h) == nv(g)
                @test edges(h) == edges(g)
                @test hash(edges(h)) == hash(edges(g))
                @test vertices(h) == vertices(g)
                @test labels(h) == labels(g)
                @test h._labels !== g._labels
                @test iscanon(h) == iscanon(g)
                @test h == g
            end
        end
    end

    @testset "blockdiag" begin
        es = [Edge(1, 2), Edge(2, 1), Edge(2, 3), Edge(3, 2)]
        for (_, ng, spng) in testgraphcollection([es])
            for g in (ng, spng)
                g0 = is_directed(g) ? DiGraph(g) : Graph(g)

                bb_ng = blockdiag(g, g)
                bb_g = typeof(g)(blockdiag(g0, g0))
                @test bb_ng == bb_g
            end
        end

        ### the dense blocks are copied word by word, which has to survive every offset and word type
        for W in (UInt8, UInt16, UInt32, UInt64), ng in (0, 1, 7, 8, 9, 17, 63, 64, 65), nh in (0, 1, 8, 17, 65)
            Ag = rand(rng, Bool, ng, ng)
            Ag = Ag .| transpose(Ag)
            Ah = rand(rng, Bool, nh, nh)
            Ah = Ah .| transpose(Ah)

            bd = blockdiag(DenseNautyGraph{false,W}(Ag), DenseNautyGraph{false,W}(Ah))
            reference = zeros(Bool, ng + nh, ng + nh)
            reference[1:ng, 1:ng] = Ag
            reference[(ng + 1):end, (ng + 1):end] = Ah

            @test nv(bd) == ng + nh
            @test collect(bd.graphset) == reference
            @test ne(bd) == ne(DenseNautyGraph{false,W}(Ag)) + ne(DenseNautyGraph{false,W}(Ah))
        end

        # graphs of different word types fall back to an elementwise copy
        Ag = rand(rng, Bool, 20, 20)
        Ag = Ag .| transpose(Ag)
        Ah = rand(rng, Bool, 13, 13)
        Ah = Ah .| transpose(Ah)
        bd = blockdiag(DenseNautyGraph{false,UInt64}(Ag), DenseNautyGraph{false,UInt32}(Ah))
        reference = zeros(Bool, 33, 33)
        reference[1:20, 1:20] = Ag
        reference[21:end, 21:end] = Ah
        @test collect(bd.graphset) == reference

        ### compactifying a removal gives back the words the survivors no longer need
        for D in (false, true), (n0, keep) in ((80, 5), (200, 70), (300, 64)), compactify in (false, true)
            A = rand(rng, Bool, n0, n0)
            D || (A = A .| transpose(A))
            g = DenseNautyGraph{D}(A)
            widthbefore = g.graphset.m
            rem_vertices!(g, collect((keep + 1):n0); compactify)

            @test nv(g) == keep
            @test length(g.graphset.words) == g.graphset.n * g.graphset.m
            if compactify
                @test g.graphset.m == cld(keep, NautyGraphs.wordsize(UInt))
            else
                @test g.graphset.m == widthbefore
            end

            # either way the graph is indistinguishable from the same one built directly
            reference = DenseNautyGraph{D}(A[1:keep, 1:keep])
            @test g == reference
            @test ne(g) == ne(reference)
            @test hash(g) == hash(reference)
            @test canonical_id(g) == canonical_id(reference)
        end

        # a single removal takes the flag too
        A = rand(rng, Bool, 70, 70)
        g = NautyGraph(A .| transpose(A))
        @test rem_vertex!(g, 70; compactify=true)
        @test g.graphset.m == cld(69, NautyGraphs.wordsize(UInt))
        @test rem_vertex!(g, 99; compactify=true) == false

        ### a graphset is copied and validated like any other matrix, whether or not the word type is named
        gset = NautyGraphs.Graphset{UInt64}(rand(rng, Bool, 12, 12))
        for g in (DenseNautyGraph{true}(gset), DenseNautyGraph{true,UInt64}(gset), DenseNautyGraph{true,UInt32}(gset))
            @test g.graphset !== gset
            @test collect(g.graphset) == collect(gset)
            add_edge!(g, 1, 1) || rem_edge!(g, 1, 1)
            @test collect(g.graphset) != collect(gset)
        end
        @test DenseNautyGraph{true}(NautyGraphs.Graphset{UInt32}(rand(rng, Bool, 5, 5))) isa DenseNautyGraph{true,UInt32}
        @test labels(DenseNautyGraph{true}(gset; vertex_labels=1:12)) == 1:12
        @test_throws ArgumentError DenseNautyGraph{true}(gset; vertex_labels=1:3)
        asymmetric = NautyGraphs.Graphset{UInt64}(Bool[0 1; 0 0])
        @test_throws ArgumentError DenseNautyGraph{false}(asymmetric)
        @test_throws ArgumentError DenseNautyGraph{false,UInt64}(asymmetric)
        @test_throws ArgumentError DenseNautyGraph{false,UInt32}(asymmetric)
    end

    @testset "edgelist layout" begin
        # `_freeslot` promises that no slot before it is free; every operation has to keep that true
        function check_freeslot(g)
            @test all(g.e[k] != NautyGraphs.NONEIGHBOR for k in 1:min(g._freeslot - 1, length(g.e)))
            @test g.nde == count(!=(NautyGraphs.NONEIGHBOR), g.e)
            return
        end

        ### the vertex offsets are sized for nauty, not inferred from a float literal
        @test SpNautyGraph(5).v isa Vector{Csize_t}
        @test SpNautyDiGraph(5).v isa Vector{Csize_t}

        ### every constructor lays the edgelist down exactly packed, with no slots to reclaim
        for D in (false, true)
            source = D ? DiGraph(cycle_graph(6)) : cycle_graph(6)
            for g in (SparseNautyGraph{D}(source),
                      SparseNautyGraph{D}(collect(edges(source))),
                      SparseNautyGraph{D}(Matrix(adjacency_matrix(source))))
                @test length(g.e) == g.nde
                @test ne(g) == ne(source)
                @test edges(g) == edges(source)
                check_freeslot(g)
            end
        end

        # a weighted matrix inserts on every nonzero, so the edgelist has to be sized the same way
        g = SpNautyGraph([0 2 0; 2 0 3; 0 3 0])
        @test ne(g) == 2
        @test length(g.e) == g.nde == 4
        check_freeslot(g)

        ### blockdiag must not renumber the free slots of the right-hand graph into real vertices
        h = SpNautyGraph(3)
        add_edge!(h, 1, 2)
        add_edge!(h, 1, 3)
        rem_edge!(h, 1, 3)
        bd = blockdiag(h, h)
        @test bd.nde == count(!=(NautyGraphs.NONEIGHBOR), bd.e)
        @test collect(edges(bd)) == [Edge(1, 2), Edge(4, 5)]
        check_freeslot(bd)

        # a vertex of the right-hand graph still has no list of its own, wherever its offset points
        @test add_edge!(bd, 6, 6)
        @test collect(edges(bd)) == [Edge(1, 2), Edge(4, 5), Edge(6, 6)]
        check_freeslot(bd)

        ### removing vertices gives the same graph whether or not the edgelist is compactified
        for D in (false, true), compactify in (false, true)
            source = D ? DiGraph(random_regular_graph(30, 4; rng)) : random_regular_graph(30, 4; rng)
            g = SparseNautyGraph{D}(source)
            edgelistsize = length(g.e)
            inds = [2, 7, 8, 20]
            rem_vertices!(g, inds; compactify)
            reference, _ = induced_subgraph(source, setdiff(1:30, inds))
            @test nv(g) == nv(reference)
            @test ne(g) == ne(reference)
            @test edges(g) == edges(reference)
            @test length(g.v) == length(g.d) == length(labels(g)) == nv(g)
            check_freeslot(g)

            # compactifying hands the freed slots back, the default leaves them for later insertions
            if compactify
                @test length(g.e) == g.nde
            else
                @test length(g.e) == edgelistsize
            end
        end

        # the default removal must not allocate a new edgelist
        g = SpNautyDiGraph(DiGraph(random_regular_graph(200, 4; rng)))
        edgelist = g.e
        rem_vertices!(g, [3, 40, 41, 150])
        @test g.e === edgelist

        # a neighborlist started after the removal picks up one of the freed slots
        before = length(g.e)
        add_vertex!(g)
        @test add_edge!(g, nv(g), 1)
        @test length(g.e) == before
        check_freeslot(g)

        # removing every vertex leaves an empty graph either way
        for compactify in (false, true)
            g = SpNautyGraph(cycle_graph(5))
            @test rem_vertices!(g, 1:5; compactify)
            @test nv(g) == 0
            @test ne(g) == 0
            @test g.nde == 0
            check_freeslot(g)
        end

        ### a shared buffer has to give the same answer as a fresh one, however stale or short
        sharedbuffer = Cint[]
        for D in (false, true), compactify in (false, true)
            source = D ? DiGraph(random_regular_graph(24, 4; rng)) : random_regular_graph(24, 4; rng)
            inds = [1, 5, 6, 17]

            fresh = SparseNautyGraph{D}(source)
            rem_vertices!(fresh, inds; compactify)
            shared = SparseNautyGraph{D}(source)
            rem_vertices!(shared, inds; compactify, buffer=sharedbuffer)

            @test fresh == shared
            @test labels(fresh) == labels(shared)
            @test (shared.nde, shared._freeslot) == (fresh.nde, fresh._freeslot)
            @test length(sharedbuffer) >= nv(shared) + length(inds)
            check_freeslot(shared)
        end

        # the buffer grows to fit and is reusable across graphs of different sizes
        buffer = Vector{Cint}(undef, 3)
        @test buffer isa Vector{Cint}
        @test length(buffer) == 3
        for n in (5, 40, 9)
            g = SpNautyGraph(cycle_graph(n))
            reference = SpNautyGraph(cycle_graph(n))
            @test rem_vertices!(g, [2, 3]; buffer)
            @test rem_vertices!(reference, [2, 3])
            @test g == reference
        end

        ### a single removal goes through the same paths
        for D in (false, true), compactify in (false, true)
            source = D ? DiGraph(cycle_graph(7)) : cycle_graph(7)
            g = SparseNautyGraph{D}(source)
            @test rem_vertex!(g, 3; compactify)
            reference, _ = induced_subgraph(source, [1, 2, 4, 5, 6, 7])
            @test nv(g) == nv(reference)
            @test edges(g) == edges(reference)
            check_freeslot(g)
            @test rem_vertex!(g, 99; compactify) == false
        end

        ### unsorted or repeated indices are rejected before anything is mutated
        for D in (false, true)
            g = SparseNautyGraph{D}(cycle_graph(6))
            before = (g.nv, g.nde, copy(g.e), copy(g.v), copy(g.d), copy(labels(g)))
            for inds in ([3, 1], [2, 2], [1, 3, 2])
                @test_throws ArgumentError rem_vertices!(g, inds)
                @test (g.nv, g.nde, g.e, g.v, g.d, labels(g)) == before
            end

            dense = DenseNautyGraph{D}(cycle_graph(6))
            densebefore = (nv(dense), ne(dense), copy(dense.graphset.words), copy(labels(dense)))
            for inds in ([3, 1], [2, 2], [1, 3, 2])
                @test_throws ArgumentError rem_vertices!(dense, inds)
                @test (nv(dense), ne(dense), dense.graphset.words, labels(dense)) == densebefore
            end
        end

        ### `ne` reads a maintained self-loop count, so it has to survive every way a loop appears
        loopcount(g) = count(v -> has_edge(g, v, v), vertices(g))
        for D in (false, true)
            edgelist = [Edge(1, 1), Edge(1, 2), Edge(2, 2), Edge(2, 3), Edge(1, 1)]
            matrix = [1 1 0; 1 1 1; 0 1 0]
            source = D ? DiGraph(3) : Graph(3)
            add_edge!(source, 1, 1)
            add_edge!(source, 1, 2)

            for g in (SparseNautyGraph{D}(edgelist), SparseNautyGraph{D}(matrix), SparseNautyGraph{D}(source))
                @test g._nloops == loopcount(g)
                @test ne(g) == length(collect(edges(g)))
            end

            # and through every operation that can add or drop one
            g = SparseNautyGraph{D}(4)
            @test add_edge!(g, 2, 2) && add_edge!(g, 1, 2) && add_edge!(g, 3, 3)
            @test g._nloops == loopcount(g) == 2
            @test ne(g) == length(collect(edges(g)))

            @test rem_edge!(g, 3, 3)
            @test g._nloops == loopcount(g) == 1
            @test copy(g)._nloops == 1
            @test blockdiag(g, g)._nloops == 2
            @test ne(blockdiag(g, g)) == 2 * ne(g)

            for compactify in (false, true)
                h = copy(g)
                rem_vertices!(h, [2]; compactify)
                @test h._nloops == loopcount(h) == 0
                @test ne(h) == length(collect(edges(h)))
            end

            # canonizing permutes the vertices but cannot change how many loops there are
            k = copy(g)
            canonize!(k)
            @test k._nloops == loopcount(k) == 1
            @test ne(k) == ne(g)
        end

        ### in-degree has no reverse index, so it must agree with the forward scan it replaces
        for n in (1, 6, 40)
            source = DiGraph(n)
            for _ in 1:(3n)
                add_edge!(source, rand(rng, 1:n), rand(rng, 1:n))
            end
            g = SpNautyDiGraph(source)
            n > 2 && rem_edge!(g, first(collect(edges(g))))   # leave free slots in the edgelist
            for v in vertices(g)
                @test indegree(g, v) == sum(has_edge(g, i, v) for i in vertices(g))
                @test indegree(g, v) == length(collect(inneighbors(g, v)))
            end
        end

        ### neighborlists are kept sorted, so that reading a graph never reorders it
        issortedgraph(g) = all(issorted(collect(outneighbors(g, v))) for v in vertices(g))
        for D in (false, true)
            # arrivals out of order, removals from the middle, and nauty's own layout all have to
            # leave the lists sorted
            g = SparseNautyGraph{D}(6)
            dense = DenseNautyGraph{D}(6)
            for (s, d) in ((1, 5), (1, 2), (1, 4), (3, 6), (3, 1), (2, 2))
                add_edge!(g, s, d)
                add_edge!(dense, s, d)
            end
            @test issortedgraph(g)
            # the comparison with a dense graph walks both neighborlists in step
            @test edges(g) == edges(dense)
            @test edges(dense) == edges(g)
            @test rem_edge!(g, 1, 4)
            @test issortedgraph(g)
            canonize!(g)
            @test issortedgraph(g)
            @test issortedgraph(blockdiag(g, g))
            for compactify in (false, true)
                h = copy(g)
                rem_vertices!(h, [2]; compactify)
                @test issortedgraph(h)
            end
        end

        # so reading a graph must leave it byte for byte as it was
        for D in (false, true), canon in (false, true)
            source = D ? DiGraph(random_regular_graph(20, 4; rng)) : random_regular_graph(20, 4; rng)
            g = SparseNautyGraph{D}(source)
            canon && canonize!(g)
            before = (copy(g.e), copy(g.v), copy(g.d), g.nde, g._freeslot, g._nloops, iscanon(g))

            hash(g)
            collect(edges(g))
            canonical_id(g)
            edges(g) == edges(copy(g))
            g == copy(g)
            ne(g)
            indegree(g, 1)
            collect(inneighbors(g, 1))

            @test (copy(g.e), copy(g.v), copy(g.d), g.nde, g._freeslot, g._nloops, iscanon(g)) == before
        end

        # which is what makes it safe for several tasks to read one graph at once
        shared = SpNautyGraph(random_regular_graph(120, 6; rng))
        expected = hash(shared)
        expectedid = canonical_id(shared)
        snapshot = (copy(shared.e), copy(shared.v), copy(shared.d))
        hashes = Vector{UInt}(undef, 32)
        @sync for i in 1:32
            Threads.@spawn begin
                local h = zero(UInt)
                for _ in 1:20
                    h = hash(shared)
                    canonical_id(shared)
                end
                hashes[i] = h
            end
        end
        @test all(==(expected), hashes)
        @test canonical_id(shared) == expectedid
        @test (shared.e, shared.v, shared.d) == snapshot

        ### the layout stays consistent under repeated modification, and keeps matching a SimpleGraph
        for D in (false, true)
            g = SparseNautyGraph{D}(6)
            reference = D ? DiGraph(6) : Graph(6)
            for _ in 1:200
                op = rand(rng, 1:5)
                if op <= 2
                    s, d = rand(rng, 1:nv(g)), rand(rng, 1:nv(g))
                    @test add_edge!(g, s, d) == add_edge!(reference, s, d)
                elseif op == 3
                    s, d = rand(rng, 1:nv(g)), rand(rng, 1:nv(g))
                    @test rem_edge!(g, s, d) == rem_edge!(reference, s, d)
                elseif op == 4
                    add_vertex!(g)
                    add_vertex!(reference)
                elseif nv(g) > 1
                    i = rand(rng, 1:nv(g))
                    rem_vertices!(g, [i])
                    kept, _ = induced_subgraph(reference, setdiff(1:nv(reference), [i]))
                    reference = kept
                end
                check_freeslot(g)
            end
            @test nv(g) == nv(reference)
            @test ne(g) == ne(reference)
            @test edges(g) == edges(reference)
        end
    end

    @testset "conversion" begin
        ng = NautyGraph(; vertex_labels=1:5)
        add_edge!(ng, 1, 2)
        add_edge!(ng, 3, 4)

        spng = SpNautyGraph(ng)
        ng2 = NautyGraph(spng)
        @test ng == ng2

        ng = NautyDiGraph(; vertex_labels=1:5)
        add_edge!(ng, 1, 2)
        add_edge!(ng, 3, 4)

        spng = SpNautyDiGraph(ng)
        ng2 = NautyDiGraph(spng)
        @test ng == ng2

        for G in (NautyGraph, SpNautyGraph)
            ng = G(5)
            add_edge!(ng, 1, 2)
            add_edge!(ng, 3, 4)

            g = Graph(ng)
            ng2 = G(g)
            @test ng == ng2
        end

        for G in (NautyDiGraph, SpNautyDiGraph)
            ng = G(5)
            add_edge!(ng, 1, 2)
            add_edge!(ng, 3, 4)

            g = DiGraph(ng)
            ng2 = G(g)
            @test ng == ng2
        end

        g = Graph(5)
        @test NautyGraphs.wordtype(DenseNautyGraph{false, UInt32}(g)) == UInt32
        @test NautyGraphs.wordtype(DenseNautyGraph{false, UInt16}(g)) == UInt16
        @test NautyGraphs.wordtype(DenseNautyGraph{false, UInt8}(g)) == UInt8
        @test NautyGraphs.wordtype(DenseNautyGraph{UInt32}(g)) == UInt32
        @test NautyGraphs.wordtype(DenseNautyGraph{UInt16}(g)) == UInt16
        @test NautyGraphs.wordtype(DenseNautyGraph{UInt8}(g)) == UInt8
        
        g = Graph(5)
        for G in (DenseNautyGraph, SparseNautyGraph)
            labs = [1, 2, 3, 4, 5]
            ng = G(g; vertex_labels=labs)

            @test labels(ng) == [1, 2, 3, 4, 5]

            labs[1] = 99
            @test labels(ng) == [1, 2, 3, 4, 5]
        end

        g = Graph(5)
        for G in (DenseNautyGraph, SparseNautyGraph)
            ng = G(g)
            @test !is_directed(ng)
        end
        g = DiGraph(5)
        for G in (DenseNautyGraph, SparseNautyGraph)
            ng = G(g)
            @test is_directed(ng)
        end

        g = Graph([Edge(1, 2)])
        for G in (NautyGraph, SpNautyGraph)
            ng = G(g)
            @test has_edge(ng, 1, 2)
            @test has_edge(ng, 2, 1)
        end
        for G in (NautyDiGraph, SpNautyDiGraph)
            ng = G(g)
            @test has_edge(ng, 1, 2)
            @test has_edge(ng, 2, 1)
        end

        g = DiGraph([Edge(1, 2)])
        for G in (NautyGraph, SpNautyGraph)
            ng = G(g)
            @test has_edge(ng, 1, 2)
            @test has_edge(ng, 2, 1)
        end
        for G in (NautyDiGraph, SpNautyDiGraph)
            ng = G(g)
            @test has_edge(ng, 1, 2)
            @test !has_edge(ng, 2, 1)
        end
    end

    ## Edge iterator 
    @testset "edge iterator" begin
        A = [0 1 0 0;
             1 0 1 0;
             0 1 0 0;
             0 0 0 0]
        for (g0, g, sg) in testgraphcollection([A])
            @test edges(g) == edges(g0)
            # @test hash(edges(g)) == hash(edges(g0))
            @test edges(sg) == edges(g0)
            # @test hash(edges(sg)) == hash(edges(g0))
            @test edges(g) == edges(sg)
            @test hash(edges(g)) == hash(edges(sg))

            g1 = copy(g0)
            add_edge!(g1, 1, nv(g1))
            @test edges(g) != edges(g1)
            @test edges(sg) != edges(g1)

            g2 = copy(g0)
            add_edge!(g2, nv(g2), 1)
            @test edges(g) != edges(g2)
            @test edges(sg) != edges(g2)

            g3 = copy(g0)
            add_edge!(g3, nv(g3), nv(g3))
            @test edges(g) != edges(g3)
            @test edges(sg) != edges(g3)

            g4 = copy(g0)
            add_edge!(g4, 1, 1)
            @test edges(g) != edges(g4)
            @test edges(sg) != edges(g4)

            g5 = copy(g0)
            add_vertex!(g5)
            @test edges(g) == edges(g5)
            @test edges(sg) == edges(g5)

            add_vertex!(g)
            @test edges(g) == edges(sg)

            add_vertex!(sg)
            @test edges(g) == edges(sg)
            @test edges(g) == edges(g0)
            @test edges(sg) == edges(g0)
            @test edges(g) == edges(g5)
            @test edges(sg) == edges(g5)

            add_vertex!(g)
            add_vertex!(sg)
            add_edge!(g, nv(g), nv(g))
            @test edges(g) != edges(sg)
            @test hash(edges(g)) != hash(edges(sg))


            add_edge!(sg, nv(g), nv(g))
            @test edges(g) == edges(sg)
            @test edges(g) != edges(g0)
            @test edges(sg) != edges(g0)
        end
    end

    @testset "spray" begin
        nverts = [1, 2, 3, 4, 5, 10, 20, 31, 32, 33, 50, 63, 64, 
                65, 100, 122, 123, 124, 125, 126, 200, 500, 1000]
        As = [rand(rng, 0:1, i, i) for i in nverts]

        wtypes = [UInt16, UInt32, UInt64]

        gs = []
        ngs_wt = []
        spngs = []
        for A in As
            Asym = Int.((A + A') .> 0)

            push!(gs, Graph(Asym))
            push!(gs, DiGraph(A))

            push!(spngs, SpNautyGraph(Asym))
            push!(spngs, SpNautyDiGraph(A))

            push!(ngs_wt, [NautyGraph{wt}(Asym) for wt in wtypes])
            push!(ngs_wt, [NautyDiGraph{wt}(A) for wt in wtypes])
        end

        for (g, ngs, spng) in zip(gs, ngs_wt, spngs), ng in ngs
            g1, ng1, spng1 = copy(g), copy(ng), copy(spng)
            g2, ng2, spng2 = copy(g), copy(ng), copy(spng)
            g3, ng3, spng3 = copy(g), copy(ng), copy(spng)
            g4, ng4, spng4 = copy(g), copy(ng), copy(spng)

            vertexedge_test(g1, ng1, spng1; edge_equal=true, vertex_equal=true)

            rv = sort(unique(rand(rng, 1:nv(ng1), 4)))
            rem_vertices!(g1, rv, keep_order=true)

            @test adjacency_matrix(g1) != adjacency_matrix(ng1)
            @test adjacency_matrix(g1) != adjacency_matrix(spng1)
            @test nv(g1) != nv(ng1)
            @test nv(g1) != nv(spng1)
            @test vertices(g1) != vertices(ng1)
            @test vertices(g1) != vertices(spng1)

            @test rem_vertices!(ng1, rv) == true
            @test rem_vertices!(spng1, rv) == true

            vertexedge_test(g1, ng1, spng1; edge_equal=true, vertex_equal=true)

            # test that all inactive bits in the graphset are zero
            @test sum(count_ones, ng1.graphset.words; init=0) == sum(ng1.graphset)

            es = edges(g2)
            if !isempty(es)
                edge = last(collect(es))

                rem_edge!(g2, edge)
                vertexedge_test(g2, ng2, spng2; edge_equal=false, vertex_equal=true)

                @test rem_edge!(ng2, edge) == true
                @test rem_edge!(spng2, edge) == true
                vertexedge_test(g2, ng2, spng2; edge_equal=true, vertex_equal=true)

                # test that all inactive bits in the graphset are zero
                @test sum(count_ones, ng2.graphset.words; init=0) == sum(ng2.graphset)
            end

            add_vertex!(g3)
            vertexedge_test(g3, ng3, spng3; edge_equal=true, vertex_equal=false)

            @test add_vertex!(spng3) == true
            @test add_vertex!(ng3) == true
            vertexedge_test(g3, ng3, spng3; edge_equal=true, vertex_equal=true)

            add_edge!(g3, 1, nv(g3))
            vertexedge_test(g3, ng3, spng3; edge_equal=false, vertex_equal=true)

            @test add_edge!(spng3, 1, nv(spng3)) == true
            @test add_edge!(ng3, 1, nv(ng3)) == true
            vertexedge_test(g3, ng3, spng3; edge_equal=true, vertex_equal=true)

            # test that all inactive bits in the graphset are zero
            @test sum(count_ones, ng3.graphset.words; init=0) == sum(ng3.graphset)

            add_vertices!(g4, 10)
            vertexedge_test(g4, ng4, spng4; edge_equal=true, vertex_equal=false)

            @test add_vertices!(spng4, 10) == 10
            @test add_vertices!(ng4, 10) == 10
            vertexedge_test(g4, ng4, spng4; edge_equal=true, vertex_equal=true)

            add_edge!(g4, 1, nv(g4))
            vertexedge_test(g4, ng4, spng4; edge_equal=false, vertex_equal=true)

            @test add_edge!(spng4, 1, nv(ng4)) == true
            @test add_edge!(ng4, 1, nv(spng4)) == true
            vertexedge_test(g4, ng4, spng4; edge_equal=true, vertex_equal=true)

            # test that all inactive bits in the graphset are zero
            @test sum(count_ones, ng4.graphset.words; init=0) == sum(ng4.graphset)
        end
    end
end