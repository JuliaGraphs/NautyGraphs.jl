using SHA
using NautyGraphs: NautyOptions, NautyStatistics

@testset verbose=true "nauty" begin
    @testset "unlabeled" begin
        es1_A = [Edge(1, 2), Edge(2, 3), Edge(2, 4)]
        es1_B = [Edge(3, 4), Edge(4, 1), Edge(4, 2)]

        for G in (NautyGraph, SpNautyGraph)
            g1 = G(es1_A)
            h1 = G(es1_B)
            @test g1 != h1
            @test g1 ≃ h1
            @test canonical_id(g1) == canonical_id(h1)

            k1 = copy(g1)
            rem_edge!(k1, 2, 3)
            @test !(k1 ≃ h1)
            @test canonical_id(k1) != canonical_id(h1)

            f1 = copy(g1)
            rem_vertex!(f1, 2)
            @test !(f1 ≃ h1)
            @test canonical_id(f1) != canonical_id(h1)

            es2_A = [Edge(1, 2), Edge(4, 1), Edge(3, 2), Edge(2, 5), Edge(1, 5)]

            g2 = G(6)
            foreach(e->add_edge!(g2, e), es2_A)

            h2 = copy(g2)
            canonize!(h2)
            @test g2 ≃ h2
            @test canonical_id(g2) == canonical_id(h2)

            es2_B = [Edge(6, 2), Edge(5, 6), Edge(3, 2), Edge(2, 4), Edge(6, 4)]

            k2 = G(es2_B)
            @test k2 ≃ g2
            @test canonical_id(k2) == canonical_id(g2)

            m2 = copy(k2)
            canonize!(m2)
            @test adjacency_matrix(m2) == adjacency_matrix(h2)

            # test that we dont error for empty graphs
            gempty = G(0)
            canonical_id(gempty)
        end
    end

    @testset "labeled" begin
        for G in (NautyGraph, SpNautyGraph)
            g = G(4; vertex_labels=[0, 0, 1, 1])
            add_edge!(g, 1, 2)
            add_edge!(g, 2, 3)
            add_edge!(g, 2, 4)

            h = G(4; vertex_labels=[1, 1, 0, 0])
            add_edge!(h, 3, 4)
            add_edge!(h, 4, 1)
            add_edge!(h, 4, 2)

            @test g ≃ h
            @test canonical_id(g) == canonical_id(h)
            
            k = G(4; vertex_labels=[1, 0, 0, 1])
            add_edge!(k, 3, 4)
            add_edge!(k, 4, 1)
            add_edge!(k, 4, 2)

            @test !(g ≃ k)
            @test canonical_id(g) != canonical_id(k)

            g2 = G(10; vertex_labels=10:-1:1)
            add_edge!(g2, 1, 2)
            add_edge!(g2, 5, 2)
            add_edge!(g2, 6, 7)
            add_edge!(g2, 8, 1)
            add_edge!(g2, 9, 10)

            canon2 = copy(g2)
            canonize!(canon2)

            canonperm2 = canonical_permutation(g2)
            @test labels(canon2) == labels(g2)[canonperm2]
        end
    end

    @testset "directed" begin
        es1_A = [Edge(1, 2), Edge(2, 3), Edge(3, 4)]
        es1_B = [Edge(4, 2), Edge(2, 3), Edge(3, 1)]

        for G in (NautyDiGraph, SpNautyDiGraph)
            g1 = G(es1_A)
            h1 = G(es1_B)
            @test g1 != h1
            @test g1 ≃ h1
            @test canonical_id(g1) == canonical_id(h1)

            k1 = copy(g1)
            rem_edge!(k1, 2, 3)
            @test !(k1 ≃ h1)
            @test canonical_id(k1) != canonical_id(h1)

            f1 = copy(g1)
            rem_vertex!(f1, 2)
            @test !(f1 ≃ h1)
            @test canonical_id(f1) != canonical_id(h1)
        end
    end

    @testset "hash" begin
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            g = NautyGraph(3; vertex_labels=[1, 2, 3])
            h = NautyGraph(3; vertex_labels=[1, 2, 3])
            add_edge!(g, 1, 2)
            add_edge!(h, 1, 2)

            @test !NautyGraphs.iscanon(g)
            @test !NautyGraphs.iscanon(h)

            @test g == h
            @test Base.hash(g) == Base.hash(h)
            # dont do this during normal use!
            g.iscanon = true
            @test Base.hash(g) == Base.hash(h)
        end
    end

    @testset "loops" begin
        for G in (NautyGraph, SpNautyGraph)
            gnoloop = NautyGraph(5)
            add_edge!(gnoloop, 1, 2)
            add_edge!(gnoloop, 3, 5)
            add_edge!(gnoloop, 5, 2)

            gloop = copy(gnoloop)
            add_edge!(gloop, 1, 1)

            @test_nowarn nauty(gloop)
            @test !is_isomorphic(gnoloop, gloop)

            gdinoloop = NautyDiGraph(5)
            add_edge!(gdinoloop, 1, 2)
            add_edge!(gdinoloop, 3, 5)
            add_edge!(gdinoloop, 5, 2)

            gdiloop = copy(gdinoloop)
            add_edge!(gdiloop, 1, 1)

            @test_nowarn nauty(gdiloop)
            @test !is_isomorphic(gdinoloop, gdiloop)
        end
    end

    @testset "canonize" begin
        for G in (NautyDiGraph, SpNautyDiGraph)
            g1 = G([Edge(2, 1), Edge(3, 1), Edge(1, 4)])
            nauty(g1; canonize=false)
            @test !iscanon(g1)

            g2 = G([Edge(2, 1), Edge(3, 1), Edge(1, 4)])
            nauty(g2; canonize=true)

            @test iscanon(g2)
            @test canonical_id(g1) == canonical_id(g2)

            g3 = G([Edge(2, 1), Edge(3, 1), Edge(1, 4)])
            @test !iscanon(g3)
            canonize!(g3)
            @test iscanon(g3)
        end

        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            # Test filtering via canonize! and Sets
            g1 = G(5)
            add_edge!(g1, 1, 2)

            g2 = G(5)
            add_edge!(g2, 3, 4)

            g3 = G(6)

            s1 = Set([g1, g2, g3])
            @test length(s1) == 3

            canonize!(g1)
            canonize!(g2)
            canonize!(g3)

            s2 = Set([g1, g2, g3])
            @test length(s2) == 2
            @test g1 in s2
            @test g2 in s2
            @test g3 in s2
        end
    end

    @testset "iscanon" begin
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            g = G(; vertex_labels=1:5)

            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)

            add_edge!(g, 1, 2)
            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)

            add_vertex!(g; vertex_label=6)
            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)

            rem_vertex!(g, 3)
            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)

            rem_edge!(g, only(edges(g)))
            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)

            setlabel!(g, 1, 99)
            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)

            setlabels!(g, 1:5)
            @test !iscanon(g)
            canonize!(g)
            @test iscanon(g)
        end

        # a graph is only marked as canonical if it has the canonical form of the default options,
        # because `is_isomorphic` and `canonical_id` do not call nauty for a marked graph
        for G in (NautyGraph, SpNautyGraph)
            g = G(path_graph(4); vertex_labels=[1, 0, 0, 0])
            h = G(path_graph(4); vertex_labels=[0, 0, 0, 1])
            canonize!(h)
            id = canonical_id(h)

            for options in ((; ignorelabels=true), (; digraph_or_loops=false))
                k = copy(g)
                nauty(k; canonize=true, options...)
                @test !iscanon(k)
                @test is_isomorphic(k, h)
                @test canonical_id(k) == id

                # the mark of an earlier canonization does not survive either
                k = copy(g)
                canonize!(k)
                nauty(k; canonize=true, options...)
                @test !iscanon(k)
                @test is_isomorphic(k, h)
                @test canonical_id(k) == id

                # canonizing with the default options afterwards restores the default form and the mark
                canonize!(k)
                @test iscanon(k)
                @test k == h
            end

            # the options that record the automorphism group leave the canonical form unchanged
            k = copy(g)
            nauty(k; canonize=true, generators=true, exact_order=true)
            @test iscanon(k)
            @test k == h

            # options passed as a `NautyOptions` follow the same rule
            k = copy(g)
            nauty(k, NautyOptions(k); canonize=true)
            @test iscanon(k)
            @test k == h
            for options in (NautyOptions(g; ignorelabels=true), NautyOptions(NautyOptions(g); tc_level=0),
                            NautyOptions(NautyOptions(g); schreier=true))
                k = copy(g)
                nauty(k, options; canonize=true)
                @test !iscanon(k)
                @test is_isomorphic(k, h)
                @test canonical_id(k) == id
            end
        end
    end

        @testset "thread safety" begin
        g = NautyGraph(3; vertex_labels=[1, 2, 3])
        add_edge!(g, 1, 2)

        thread_gs = [copy(g) for i in 1:10]
        vals = Any[nothing for i in 1:10]
        @threads for i in eachindex(vals, thread_gs)
            for j in 1:20
                vals[i] = nauty(thread_gs[i])
                sleep(0.01)
            end
        end
        @test true
    end

    @testset "wordtypes" begin
        g = NautyGraph([Edge(1, 2), Edge(2, 3), Edge(2, 4)])
        g16 = NautyGraph{UInt16}(g)
        @test g16 == g
        @test g16 ≃ g

        g32 = NautyGraph{UInt32}(g)
        @test g32 == g16
        @test g32 ≃ g16
        @test g32 == g
        @test g32 ≃ g

        g = NautyGraph(4; vertex_labels=[0, 0, 1, 1])
        add_edge!(g, 1, 2)
        add_edge!(g, 2, 3)
        add_edge!(g, 2, 4)

        g16 = NautyGraph{UInt16}(g)
        @test g16 == g
        @test g16 ≃ g

        g32 = NautyGraph{UInt32}(g)
        @test g32 == g16
        @test g32 ≃ g16
        @test g32 == g
        @test g32 ≃ g
    end

    @testset "overflow" begin
        verylarge_g = NautyGraph(50)
        _, autg = nauty(verylarge_g)
        @test order(autg) > typemax(Int64)

        verylarge_g = SpNautyGraph(50)
        _, autg = nauty(verylarge_g)
        @test order(autg) > typemax(Int64)

        # Test that canonical_id doesnt error for large graphs
        glarge = NautyGraph(200)
        canonical_id(glarge)
    end

    @testset "options" begin
        # `NautyOptions` and `NautyStatistics` are passed to C, so their memory layouts have to match nauty's
        # `optionblk` and `statsblk`
        if Sys.WORD_SIZE == 64
            @test sizeof(NautyOptions) == 128
            @test [fieldoffset(NautyOptions, i) for i in 1:fieldcount(NautyOptions)] ==
                [0, 4, 8, 12, 16, 20, 24, 32, 40, 48, 56, 64, 72, 80, 88, 92, 96, 100, 104, 112, 120]

            @test sizeof(NautyStatistics) == 88
            @test [fieldoffset(NautyStatistics, i) for i in 1:fieldcount(NautyStatistics)] ==
                [0, 8, 12, 16, 20, 24, 32, 40, 48, 56, 64, 72, 80]
        end

        g = NautyGraph(smallgraph(:petersen))

        # nauty writes to `statsblk`, so `NautyStatistics` has to be mutable
        @test ismutabletype(NautyStatistics)
        @test all(f -> getfield(NautyStatistics(), f) == 0, fieldnames(NautyStatistics))
        buffer = NautyBuffer(g)
        NautyGraphs._run!(buffer, g, NautyOptions(g))
        @test buffer.statistics.errstatus == 0
        @test buffer.statistics.grpsize1 == 120
        @test buffer.statistics.numgenerators > 0

        # Test correct assignment of dispatch vectors
        dispatches = [NautyOptions(NautyGraph{UInt16}(4)).dispatch,
                      NautyOptions(NautyGraph{UInt32}(4)).dispatch,
                      NautyOptions(NautyGraph{UInt64}(4)).dispatch,
                      NautyOptions(SpNautyGraph(4)).dispatch]
        @test all(!=(C_NULL), dispatches)
        @test allunique(dispatches)

        # Keyword constructor
        o = NautyOptions(g)
        @test o.getcanon == 1
        @test o.digraph == 1
        @test o.defaultptn == 0
        @test o.writeautoms == 0  # nauty must not write to stdout
        @test NautyOptions(g; digraph_or_loops=false).digraph == 0
        @test NautyOptions(g; ignorelabels=true).defaultptn == 1

        # Copy constructor
        base = NautyOptions(g)
        @test NautyOptions(base) === base
        @test NautyOptions(base; digraph=false).digraph == 0
        @test NautyOptions(base; digraph=false).dispatch == base.dispatch

        # the callbacks can be switched on and off in existing options
        withgens = NautyOptions(base; generators=true, exact_order=true)
        @test withgens.userautomproc == NautyOptions(g; generators=true).userautomproc
        @test withgens.userlevelproc == NautyOptions(g; exact_order=true).userlevelproc
        @test NautyOptions(withgens; generators=false).userautomproc == C_NULL
        @test NautyOptions(withgens; generators=false).userlevelproc == withgens.userlevelproc
        @test NautyOptions(withgens; exact_order=false).userlevelproc == C_NULL

        # without these keywords, the installed callbacks are kept, including callbacks that were set by hand
        @test NautyOptions(withgens; digraph=false).userautomproc == withgens.userautomproc
        @test NautyOptions(withgens; digraph=false).userlevelproc == withgens.userlevelproc
        handset = NautyOptions(base.getcanon, base.digraph, base.writeautoms, base.writemarkers,
                base.defaultptn, base.cartesian, base.linelength, base.outfile, base.userrefproc,
                Ptr{Cvoid}(UInt(0xdeadbeef)), Ptr{Cvoid}(UInt(0xfeedface)), base.usernodeproc,
                base.usercanonproc, base.invarproc, base.tc_level, base.mininvarlevel,
                base.maxinvarlevel, base.invararg, base.dispatch, base.schreier,
                base.extra_options)
        @test NautyOptions(handset; digraph=false).userautomproc == Ptr{Cvoid}(UInt(0xdeadbeef))
        @test NautyOptions(handset; digraph=false).userlevelproc == Ptr{Cvoid}(UInt(0xfeedface))
        @test NautyOptions(handset; generators=false).userautomproc == C_NULL
    end

    @testset "canonization options" begin
        for G in (NautyGraph, NautyGraph{UInt32}, SpNautyGraph)
            g = G(12; vertex_labels=rand(rng, 0:2, 12))
            for e in edges(erdos_renyi(12, 0.4; rng))
                add_edge!(g, e)
            end
            h = g[randperm(rng, 12)]
            other = copy(g)
            add_edge!(other, 1, 2) || rem_edge!(other, 1, 2)

            for options in (NautyOptions(g; digraph_or_loops=false), NautyOptions(NautyOptions(g); tc_level=0),
                            NautyOptions(NautyOptions(g); schreier=true))
                # all functions use the canonical form of the given options
                @test is_isomorphic(g, h; options)
                @test !is_isomorphic(g, other; options)
                @test canonical_id(g; options) == canonical_id(h; options)
                @test canonical_id(g; options) != canonical_id(other; options)

                cg, permg = canonical(g; options)
                ch, _ = canonical(h; options)
                @test cg == ch
                @test cg == g[permg]
                @test permg == canonical_permutation(g; options)
                @test !iscanon(cg)

                k = copy(g)
                @test canonize!(k; options) == permg
                @test k == cg
                @test !iscanon(k)

                # the canonized graph is not marked, so nauty runs again and returns the same form
                @test canonical_id(k; options) == canonical_id(g; options)
                @test canonical(k; options)[1] == k
                @test is_isomorphic(k, h; options)

                # the mark of the default options is not used for other options
                d = copy(g)
                canonize!(d)
                @test iscanon(d)
                @test canonical_id(d; options) == canonical_id(g; options)
                @test canonical(d; options)[1] == cg
                @test is_isomorphic(d, canonical(h)[1]; options)

                # calls that do not canonize `d` leave the graph and its mark unchanged
                canonical_permutation(d; options)
                automorphism_group(d; options)
                nauty(d, options)
                @test iscanon(d)
                @test d == canonical(g)[1]

                canonize!(d; options)
                @test d == cg
                @test !iscanon(d)

                # canonizing with the default options again restores the default form and the mark
                canonize!(d)
                @test iscanon(d)
                @test d == canonical(g)[1]

                # buffers and options can be combined
                @test canonical_id(g; buffer=NautyBuffer(g), options) == canonical_id(g; options)
                @test is_isomorphic(g, h; buffers=(NautyBuffer(g), NautyBuffer(h)), options)

                @inferred canonize!(copy(g); options)
                @inferred canonical(g; options)
                @inferred canonical_permutation(g; options)
                @inferred canonical_id(g; options)
                @inferred is_isomorphic(g, h; options)
                @inferred automorphism_group(g; options)
            end

            # options that are equal to the default options use and set the mark
            k = copy(g)
            canonize!(k; options=NautyOptions(k))
            @test iscanon(k)
            @test k == canonical(g)[1]
            @test canonical_id(k; options=NautyOptions(k)) == canonical_id(g)
            @test iscanon(canonical(g; options=NautyOptions(g))[1])
            @test is_isomorphic(k, canonical(h)[1]; options=NautyOptions(k))

            # the automorphism group is the one for the given options
            cycle = G(6; vertex_labels=[1, 0, 0, 0, 0, 0])
            for i in 1:6
                add_edge!(cycle, i, mod1(i + 1, 6))
            end
            @test order(automorphism_group(cycle)) == 2
            @test order(automorphism_group(cycle; options=NautyOptions(cycle))) == 2
            unlabeled = automorphism_group(cycle; options=NautyOptions(cycle; ignorelabels=true))
            @test order(unlabeled) == 12
            @test orbits(unlabeled) == ones(Int, 6)
            @test !isempty(generators(unlabeled))
        end

        # options have to be built for the type of the graph that they are used with
        graphs = map((NautyGraph, NautyGraph{UInt32}, SpNautyGraph, NautyDiGraph)) do G
            g = G(4)
            add_edge!(g, 1, 2)
            add_edge!(g, 2, 3)
            g
        end
        dense, dense32, sparse, directed = graphs
        for (g, options) in ((dense32, NautyOptions(dense)), (sparse, NautyOptions(dense)), (dense, NautyOptions(sparse)),
                             (directed, NautyOptions(dense; digraph_or_loops=false)))
            @test_throws ArgumentError canonize!(copy(g); options)
            @test_throws ArgumentError canonical(g; options)
            @test_throws ArgumentError canonical_permutation(g; options)
            @test_throws ArgumentError canonical_id(g; options)
            @test_throws ArgumentError is_isomorphic(g, copy(g); options)
            @test_throws ArgumentError automorphism_group(g; options)
            @test_throws ArgumentError nauty(g, options)

            # also for graphs that are marked as canonical
            k = copy(g)
            canonize!(k)
            @test_throws ArgumentError canonical_id(k; options)
            @test_throws ArgumentError is_isomorphic(k, copy(k); options)
        end
    end

    @testset "canonical" begin
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            g = G(6; vertex_labels=[3, 1, 4, 1, 5, 9])
            add_edge!(g, 1, 2); add_edge!(g, 2, 3); add_edge!(g, 5, 6)
            before = copy(g)

            h, perm = canonical(g)

            # `g` is unchanged, and `h` is its canonical form
            @test g == before
            @test !iscanon(g)
            @test iscanon(h)
            @test h ≃ g
            @test canonical_id(h) == canonical_id(g)
            @test perm == canonical_permutation(g)
            @test labels(h) == labels(g)[perm]
            @test ne(h) == ne(g)
            @test nv(h) == nv(g)

            # the result agrees with `canonize!`
            k = copy(g)
            permk = canonize!(k)
            @test perm == permk
            @test h == k

            # for a canonical graph, the result is a copy that shares no memory with the input
            h2, perm2 = canonical(h)
            @test h2 == h
            @test perm2 == 1:nv(h)
            @test h2 !== h
            @test labels(h2) !== labels(h)
            if h isa NautyGraphs.DenseNautyGraph
                @test h2.graphset.words !== h.graphset.words
            else
                @test h2.e !== h.e && h2.v !== h.v && h2.d !== h.d
            end

            # graphs without vertices are supported
            e, ep = canonical(G(0))
            @test nv(e) == 0 && isempty(ep)
        end
    end

    @testset "canonical_id stability" begin
        # `canonical_id` hashes a specific byte layout. A change of this layout invalidates all ids that users have
        # stored, so the ids of some graphs are fixed here.
        @test canonical_id(NautyGraph(smallgraph(:petersen))) ==
            41318317913488837734360009271770145373
        @test canonical_id(SpNautyGraph(smallgraph(:petersen))) ==
            173868311105659546303316759195715112189
        @test canonical_id(NautyDiGraph([Edge(1, 2), Edge(2, 3), Edge(3, 4), Edge(4, 5), Edge(5, 1)])) ==
            295248309473264944339498477569561032550

        # the hash depends neither on the layout of the adjacency lists nor on whether the graph was canonized
        # in-place before
        for G in (NautyGraph, SpNautyGraph)
            g = G(smallgraph(:petersen))
            h, _ = canonical(g)
            k = copy(g); canonize!(k)
            @test canonical_id(g) == canonical_id(h) == canonical_id(k)
        end

        # the hash function accepts all array types that `canonical_id` passes to it
        digest(x) = (ctx = SHA.SHA256_CTX(); NautyGraphs._shaupdate!(ctx, x); SHA.digest!(ctx))
        for x in (Cint[3, 1, 4, 1, 5], collect(1:50), view(collect(1:20), [7, 2, 19, 4]), Cint[])
            @test digest(x) == digest(collect(x))
        end

        # padding words do not change the hash
        a = NautyGraph(erdos_renyi(12, 0.4; seed=1))
        b = copy(a)
        increase_padding!(b.graphset, 2)
        @test b.graphset.m > cld(nv(b), 64)
        @test a == b && canonical_id(a) == canonical_id(b)
    end

    @testset "automorphisms" begin
        # `p` is an automorphism if it is a permutation that preserves both labels and adjacency
        function isautomorphism(g, p)
            length(p) == nv(g) && isperm(p) || return false
            all(label(g, p[i]) == label(g, i) for i in vertices(g)) || return false
            return all(has_edge(g, p[src(e)], p[dst(e)]) for e in edges(g))
        end

        # all elements of the group that the generators generate, computed by breadth-first search
        function closure(gens, n)
            identity = collect(Cint(1):Cint(n))
            elements = Set([identity])
            queue = [identity]
            while !isempty(queue)
                q = pop!(queue)
                for gen in gens
                    r = gen[q]
                    r in elements && continue
                    push!(elements, r)
                    push!(queue, r)
                end
            end
            return elements
        end

        # the generators and the exact order are only computed on request
        g = NautyGraph(smallgraph(:petersen))
        _, autg = nauty(g)
        @test isnothing(generators(autg))
        @test order(autg) isa Float64
        @test order(autg) == 120
        @test NautyOptions(g).userautomproc == C_NULL
        @test NautyOptions(g).userlevelproc == C_NULL
        @test NautyOptions(g; generators=true).userautomproc != C_NULL
        @test NautyOptions(g; exact_order=true).userlevelproc != C_NULL

        # the two keywords are independent of each other
        @test isnothing(generators(nauty(g; exact_order=true)[2]))
        @test order(nauty(g; exact_order=true)[2]) isa BigInt
        @test order(nauty(g; generators=true)[2]) isa Float64

        # the generators are automorphisms, and their number agrees with the number that nauty reports
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph),
            base in (smallgraph(:petersen), complete_graph(5), path_graph(6), cycle_graph(7),
                     erdos_renyi(9, 0.4; seed=3))

            h = G(base)
            _, autg = nauty(h; generators=true, exact_order=true)

            probe = NautyBuffer(h)
            NautyGraphs._run!(probe, h, NautyOptions(h))
            @test length(generators(autg)) == probe.statistics.numgenerators

            @test all(p -> isautomorphism(h, p), generators(autg))
            @test length(closure(generators(autg), nv(h))) == order(autg)
        end

        # exact orders of groups with a known order
        for (base, truth) in ((smallgraph(:petersen), big(120)), (complete_graph(6), big(720)),
                              (cycle_graph(8), big(16)), (path_graph(5), big(2)),
                              (complete_graph(1), big(1)))
            _, autg = nauty(NautyGraph(base); exact_order=true)
            @test order(autg) == truth
        end

        # the exact order is correct for orders that a `Float64` cannot represent
        _, autg = nauty(NautyGraph(50); exact_order=true)
        @test order(autg) == factorial(big(50))
        _, autg = nauty(NautyGraph(200); exact_order=true)
        @test order(autg) == factorial(big(200))
        @test order(nauty(NautyGraph(200))[2]) == Inf

        # vertex labels reduce the group
        labeled = NautyGraph(4; vertex_labels=[1, 1, 2, 2])
        _, autg = nauty(labeled; generators=true, exact_order=true)
        @test order(autg) == 4
        @test all(p -> isautomorphism(labeled, p), generators(autg))

        # empty and single-vertex graphs
        for G in (NautyGraph, SpNautyGraph)
            _, autg = nauty(G(0); generators=true, exact_order=true)
            @test isempty(generators(autg))
            @test order(autg) == 1

            _, autg = nauty(G(1); generators=true, exact_order=true)
            @test isempty(generators(autg))
            @test order(autg) == 1
        end

        # a later run does not modify the generators that an earlier run returned
        _, first = nauty(NautyGraph(smallgraph(:petersen)); generators=true)
        kept = deepcopy(generators(first))
        _, second = nauty(NautyGraph(complete_graph(6)); generators=true)
        @test generators(first) == kept
        @test generators(first) !== generators(second)

        # with `canonize=true`, the group is converted to the vertex numbering of the canonized graph
        k = NautyGraph(smallgraph(:petersen))
        _, plain = nauty(k; generators=true, exact_order=true)
        _, autg = nauty(k; canonize=true, generators=true, exact_order=true)
        @test iscanon(k)
        @test order(autg) == order(plain)
        @test all(p -> isautomorphism(k, p), generators(autg))
        @test length(closure(generators(autg), nv(k))) == order(autg)
        # the orbits form the same partition in the new numbering
        @test sort(length.(orbit_partition(autg))) == sort(length.(orbit_partition(plain)))
        @test orbits(autg) == [minimum(o) for v in vertices(k)
                               for o in orbit_partition(autg) if v in o]

        # the same holds for a graph whose orbits are neither single vertices nor the whole vertex set
        m = NautyGraph(path_graph(5))
        _, mplain = nauty(m; generators=true)
        _, mcanon = nauty(m; canonize=true, generators=true)
        @test all(p -> isautomorphism(m, p), generators(mcanon))
        @test sort(length.(orbit_partition(mcanon))) == sort(length.(orbit_partition(mplain)))

        # orbits use one-based vertex numbers and assign to each vertex the smallest vertex of its orbit
        _, autg = nauty(NautyGraph(path_graph(5)))
        @test orbits(autg) == Cint[1, 2, 3, 2, 1]
        @test orbit_partition(autg) == [[1, 5], [2, 4], [3]]
        @test all(v -> orbits(autg)[v] in vertices(NautyGraph(path_graph(5))), 1:5)

        # a graph without nontrivial automorphisms has one orbit per vertex
        rigid = NautyGraph(erdos_renyi(12, 0.5; seed=11))
        _, autg = nauty(rigid; generators=true)
        @test order(autg) == 1
        @test orbits(autg) == Cint.(1:12)
        @test orbit_partition(autg) == [[v] for v in 1:12]

        # the trivial group has an empty set of generators, because the identity is never included in the generators
        @test isempty(generators(autg))
        @test closure(generators(autg), nv(rigid)) == Set([collect(Cint(1):Cint(nv(rigid)))])
        @test length(closure(generators(autg), nv(rigid))) == order(autg)

        # printing
        limited(x) = sprint((io, y) -> show(IOContext(io, :limit => true), y), x)
        plain(x) = sprint((io, y) -> show(IOContext(io, :limit => true), MIME"text/plain"(), y), x)

        petersen = automorphism_group(NautyGraph(smallgraph(:petersen)))
        @test limited(petersen) == "AutomorphismGroup(order=120, vertices=10, orbits=1, generators=4)"
        @test plain(petersen) == """
            AutomorphismGroup
              order       120
              vertices    10
              orbits      1
              generators  4"""

        # if the generators were not computed, this is printed instead of a count of zero
        nogens = nauty(NautyGraph(path_graph(5)))[2]
        @test limited(nogens) == "AutomorphismGroup(order=2.0, vertices=5, orbits=3)"
        @test occursin("generators  not computed", plain(nogens))

        # an order with hundreds of digits is only abbreviated if the output is limited
        huge = automorphism_group(NautyGraph(200))
        @test occursin("(375 digits)", limited(huge))
        @test occursin("vertices=200, orbits=1, generators=199", limited(huge))
        @test occursin(string(factorial(big(200))), sprint(show, huge))

        # keywords other than `canonize` are passed to `NautyOptions`
        labeled2 = NautyGraph(4; vertex_labels=[1, 1, 2, 2])
        @test order(nauty(labeled2)[2]) == 4
        @test order(nauty(labeled2; ignorelabels=true)[2]) == 24
        @test order(nauty(labeled2; ignorelabels=true, exact_order=true)[2]) == big(24)
        @test nauty(labeled2; digraph_or_loops=false) isa Tuple
        @test_throws MethodError nauty(labeled2; nosuchoption=true)

        # `automorphism_group` computes all properties of the group and does not modify the graph
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            base = G(smallgraph(:petersen))
            snapshot = copy(base)
            autg = automorphism_group(base)

            @test base == snapshot
            @test !iscanon(base)
            @test order(autg) isa BigInt
            @test order(autg) == 120
            @test !isnothing(generators(autg))
            @test all(p -> isautomorphism(base, p), generators(autg))
            @test length(closure(generators(autg), nv(base))) == order(autg)
            @test orbit_partition(autg) == [collect(1:10)]

            # the result agrees with the corresponding call of `nauty`
            _, viaanauty = nauty(base; generators=true, exact_order=true)
            @test order(autg) == order(viaanauty)
            @test orbits(autg) == orbits(viaanauty)
        end

        # labeled graphs and graphs without nontrivial automorphisms are supported
        labeled3 = NautyGraph(6; vertex_labels=[1, 1, 1, 2, 2, 2])
        add_edge!(labeled3, 1, 4); add_edge!(labeled3, 2, 5); add_edge!(labeled3, 3, 6)
        autg = automorphism_group(labeled3)
        @test order(autg) == 6
        @test all(p -> isautomorphism(labeled3, p), generators(autg))
        @test length(closure(generators(autg), nv(labeled3))) == order(autg)

        autg = automorphism_group(NautyGraph(erdos_renyi(12, 0.5; seed=11)))
        @test order(autg) == 1
        @test isempty(generators(autg))

        # with explicit options, the group contains the parts that the options were constructed to record
        _, autg = nauty(g, NautyOptions(g; generators=true))
        @test length(generators(autg)) == 4
        _, autg = nauty(g, NautyOptions(g; exact_order=true))
        @test order(autg) == big(120)

        # the buffer is task-local
        buffers = fetch.([Threads.@spawn objectid(NautyGraphs.automorphism_buffer()) for _ in 1:4])
        @test length(unique(buffers)) == 4

        results = fetch.([Threads.@spawn begin
            h = NautyGraph(smallgraph(:petersen))
            _, a = nauty(h; generators=true, exact_order=true)
            (order(a), length(generators(a)), all(p -> isautomorphism(h, p), generators(a)))
        end for _ in 1:8])
        @test all(==((big(120), 4, true)), results)

        # an error in a callback is reported as an exception after the run
        NautyGraphs.automorphism_buffer().errorcode = NautyGraphs._OUT_OF_MEMORY
        @test_throws OutOfMemoryError NautyGraphs._check_automorphism_buffer()
        NautyGraphs._reset_automorphism_buffer!()
        @test NautyGraphs._check_automorphism_buffer() === nothing

        # A callback has to record an error instead of throwing, because the exception would pass through nauty's
        # C frames. A negative length makes the allocation fail in the same way as insufficient memory, and the
        # pointer arguments do not have to be valid for this.
        @test NautyGraphs._record_generator(Cint(0), Ptr{Cint}(C_NULL), Ptr{Cint}(C_NULL),
                Cint(0), Cint(0), Cint(-1)) === nothing
        @test NautyGraphs.automorphism_buffer().errorcode == NautyGraphs._OUT_OF_MEMORY
        @test isempty(NautyGraphs.automorphism_buffer().generators)
        @test_throws OutOfMemoryError NautyGraphs._check_automorphism_buffer()
        NautyGraphs._reset_automorphism_buffer!()

        # options that do not match the graph, or that disable the canonical form, are rejected
        directed = NautyDiGraph([Edge(1, 2), Edge(2, 3)])
        @test_throws ArgumentError nauty(directed; digraph_or_loops=false)
        @test_throws ArgumentError nauty(directed, NautyOptions(directed; digraph_or_loops=false))
        @test_throws ArgumentError nauty(g, NautyOptions(NautyOptions(g); getcanon=0))
    end

    @testset "buffer" begin
        # a reused buffer gives the same results as a new one, although it still contains the data of the previous run
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            shared = NautyBuffer(G(1))
            for n in (0, 1, 7, 33, 64, 65, 40, 5), p in (0.0, 0.35, 1.0)
                g = G(erdos_renyi(n, p; seed=n + 1))
                @test canonical_id(g; buffer=shared) == canonical_id(g)
                @test canonical_permutation(g; buffer=shared) == canonical_permutation(g)

                inplace, fresh = copy(g), copy(g)
                @test canonize!(inplace; buffer=shared) == canonize!(fresh)
                @test inplace == fresh
            end
        end

        # with `canonize=true`, the vertex labels, the orbits and the generators are reordered with temporary storage
        # of the buffer, which gives the same results for a reused buffer as for a new one
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            shared = NautyBuffer(G(1))
            for n in (0, 1, 7, 33, 64, 65, 40, 5), p in (0.0, 0.35, 1.0)
                g = G(erdos_renyi(n, p; seed=n + 1))
                setlabels!(g, [mod(v, 3) for v in 1:n])

                inplace, fresh = copy(g), copy(g)
                p1, a1 = nauty(inplace; canonize=true, generators=true, exact_order=true, buffer=shared)
                p2, a2 = nauty(fresh; canonize=true, generators=true, exact_order=true)
                @test p1 == p2
                @test inplace == fresh
                @test labels(inplace) == labels(fresh) == labels(g)[p1]
                @test orbits(a1) == orbits(a2)
                @test generators(a1) == generators(a2)
                @test order(a1) == order(a2)

                # the reordered orbits and generators describe the automorphism group of the canonized graph
                a3 = automorphism_group(inplace)
                @test orbits(a1) == orbits(a3)
                @test all(a -> inplace[a] == inplace, generators(a1))
            end
        end

        # Labels that define a nontrivial coloring use `ptn`. Its last entry was previously not written when a buffer
        # was reused, so it contained the value of the previous run.
        shared = NautyBuffer(NautyGraph(1))
        for labelling in ([1, 1, 2, 2, 3], [1, 2, 3, 4, 5], [7, 7, 7, 7, 7], [2, 1, 2, 1, 2])
            g = NautyGraph(path_graph(5))
            setlabels!(g, labelling)
            @test canonical_id(g; buffer=shared) == canonical_id(g)
        end

        # a buffer is resized to the graph, and no data of the previous run remains
        big = NautyGraph(erdos_renyi(80, 0.3; seed=4))
        small = NautyGraph(erdos_renyi(6, 0.5; seed=5))
        shared = NautyBuffer(big)
        canonical_id(big; buffer=shared)
        @test canonical_id(small; buffer=shared) == canonical_id(small)
        @test canonical_id(big; buffer=shared) == canonical_id(big)

        # A canonized sparse graph contains only the graph that nauty wrote. After a run on a larger graph, the buffer
        # is longer than this graph, and its remaining entries were previously copied into the edge list.
        for G in (SpNautyGraph, SpNautyDiGraph)
            big = G(erdos_renyi(40, 0.3; is_directed=is_directed(G), seed=1))
            small = G(erdos_renyi(8, 0.4; is_directed=is_directed(G), seed=2))
            reference = copy(small)
            shared = NautyBuffer(big)
            canonize!(big; buffer=shared)
            canonize!(small; buffer=shared)
            canonize!(reference)

            @test length(small.v) == length(small.d) == nv(small)
            @test length(small.e) == small.nde
            @test small == reference
            @test [indegree(small, v) for v in vertices(small)] == [indegree(reference, v) for v in vertices(reference)]
            @test sum(v -> indegree(small, v), vertices(small)) == small.nde

            path = G(path_graph(4))
            bd = blockdiag(small, path)
            @test length(bd.v) == length(bd.d) == nv(bd) == 12
            @test bd == blockdiag(reference, path)
            @test [outdegree(bd, v) for v in 9:12] == [1, 2, 2, 1]
            @test count(e -> true, edges(bd)) == ne(bd)
        end

        # `nauty` and `automorphism_group` accept a buffer as well
        g = NautyGraph(smallgraph(:petersen))
        shared = NautyBuffer(g)
        @test nauty(g; buffer=shared)[1] == nauty(g)[1]
        p1, a1 = nauty(g; generators=true, exact_order=true, buffer=shared)
        p2, a2 = nauty(g; generators=true, exact_order=true)
        @test p1 == p2 && order(a1) == order(a2) && orbits(a1) == orbits(a2)
        @test generators(a1) == generators(a2)
        @test order(automorphism_group(g; buffer=shared)) == order(a2)

        # the results of `nauty` are copies, so a later run with the same buffer does not modify them
        keptperm, keptorbits = copy(p1), copy(orbits(a1))
        canonical_id(NautyGraph(complete_graph(9)); buffer=shared)
        @test p1 == keptperm
        @test orbits(a1) == keptorbits

        # a comparison of two graphs needs two buffers, because both canonical forms are needed at the same time
        h = NautyGraph(smallgraph(:petersen))
        @test is_isomorphic(g, h; buffers=(NautyBuffer(g), NautyBuffer(h)))
        @test_throws ArgumentError is_isomorphic(g, h; buffers=(shared, shared))
        k = NautyGraph(complete_graph(10))
        @test !is_isomorphic(g, k; buffers=(NautyBuffer(g), NautyBuffer(k)))

        # all vertex numbers that are returned to the caller are `Int`
        @test eltype(canonical_permutation(g)) === Int
        @test eltype(canonize!(copy(g))) === Int
        @test eltype(canonical(g)[2]) === Int
        autg = automorphism_group(g)
        @test eltype(orbits(autg)) === Int
        @test all(p -> eltype(p) === Int, generators(autg))
        @test eltype(orbit_partition(autg)[1]) === Int
    end

    @testset "run!" begin
        run! = NautyGraphs.run!
        VERSION >= v"1.11" && @test Base.ispublic(NautyGraphs, :run!)
        VERSION >= v"1.11" && @test Base.ispublic(NautyGraphs, :NautyResult)
        @test !Base.isexported(NautyGraphs, :run!)
        @test !Base.isexported(NautyGraphs, :NautyResult)

        # the results agree with the results of `nauty`
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            shared = NautyBuffer(G(1))
            for n in (0, 1, 7, 33, 64, 65, 40, 5), p in (0.0, 0.35, 1.0), canonize in (false, true)
                g = G(erdos_renyi(n, p; seed=n + 1))
                setlabels!(g, [mod(v, 3) for v in 1:n])

                inplace, reference = copy(g), copy(g)
                result = run!(shared, inplace; canonize)
                refperm, autg = nauty(reference; canonize)
                @test result isa NautyGraphs.NautyResult
                @test canonical_permutation(result) == refperm
                @test order(result) == order(autg)
                @test orbits(result) == orbits(autg)
                @test inplace == reference
                @test labels(inplace) == labels(reference)
                @test iscanon(inplace) == canonize
            end
        end

        # the results are not copies
        g = NautyGraph(smallgraph(:petersen))
        buffer = NautyBuffer(g)
        result = run!(buffer, g)
        @test canonical_permutation(result) === canonical_permutation(result)
        @test orbits(result) === orbits(result)
        @test order(result) == 120

        # another run of nauty with the same buffer overwrites the results, which are then no longer accessible
        later = run!(buffer, NautyGraph(complete_graph(4)))
        @test_throws ArgumentError canonical_permutation(result)
        @test_throws ArgumentError order(result)
        @test_throws ArgumentError orbits(result)
        @test order(later) == 24
        for overwrite! in (b -> canonical_id(g; buffer=b), b -> nauty(g; buffer=b), b -> canonize!(copy(g); buffer=b),
                b -> automorphism_group(g; buffer=b), b -> canonical(g; buffer=b),
                b -> is_isomorphic(g, copy(g); buffers=(b, NautyBuffer(g))))
            result = run!(buffer, g)
            overwrite!(buffer)
            @test_throws ArgumentError order(result)
        end

        # a function that does not run nauty leaves the buffer and the results unchanged
        canonform = copy(g)
        canonize!(canonform)
        result = run!(buffer, g)
        canonize!(canonform; buffer)
        canonical_id(canonform; buffer)
        @test order(result) == 120

        # a run that is rejected because of its options leaves the results unchanged as well
        @test_throws ArgumentError run!(buffer, g; options=NautyOptions(g; generators=true))
        @test_throws ArgumentError run!(buffer, g; options=NautyOptions(g; exact_order=true))
        @test order(result) == 120

        # nauty also runs on a graph that is already canonical
        canonized = copy(canonform)
        result = run!(buffer, canonform; canonize=true)
        @test canonform == canonized
        @test canonized[canonical_permutation(result)] == canonized
        @test order(result) == 120

        # with options that change the canonical form, the graph is not marked as canonical
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph)
            g = G(path_graph(6))
            setlabels!(g, [1, 2, 3, 1, 2, 3])
            options = NautyOptions(g; ignorelabels=true)
            inplace, reference = copy(g), copy(g)
            result = run!(NautyBuffer(g), inplace; canonize=true, options)
            refperm, autg = nauty(reference, options; canonize=true)
            @test canonical_permutation(result) == refperm
            @test order(result) == order(autg)
            @test orbits(result) == orbits(autg)
            @test inplace == reference
            @test !iscanon(inplace)
        end

        # no memory is allocated by the run and by the access to the results
        function allocated(buffer, g, canonize)
            # `local` prevents that the variable of the enclosing scope is captured, which would allocate
            return @allocated begin
                local result = run!(buffer, g; canonize)
                order(result) + sum(canonical_permutation(result)) + sum(orbits(result))
            end
        end
        for G in (NautyGraph, NautyDiGraph, SpNautyGraph, SpNautyDiGraph), canonize in (false, true)
            g = G(erdos_renyi(30, 0.3; seed=1))
            setlabels!(g, [mod(v, 3) for v in 1:30])
            buffer = NautyBuffer(g)
            allocated(buffer, copy(g), canonize)
            @test allocated(buffer, copy(g), canonize) == 0
        end
    end

    @testset "statistics" begin
        g = NautyGraph(smallgraph(:petersen))

        # the statistics of a buffer can be reused, because nauty sets every field of `statsblk` in every run
        clean = NautyBuffer(g)
        NautyGraphs._run!(clean, g)
        dirty = NautyBuffer(g)
        dirty.statistics = NautyStatistics(-99.0, -99, -99, -99, -99, 99, 99, -99, 99, 99, 99, 99, -99)
        NautyGraphs._run!(dirty, g)
        @test all(f -> getfield(dirty.statistics, f) == getfield(clean.statistics, f),
                  fieldnames(NautyStatistics))

        # a reuse for two different graphs does not carry over any values
        reused = NautyBuffer(g)
        NautyGraphs._run!(reused, NautyGraph(complete_graph(7)))
        NautyGraphs._run!(reused, g)
        @test all(f -> getfield(reused.statistics, f) == getfield(clean.statistics, f),
                  fieldnames(NautyStatistics))
    end
end

