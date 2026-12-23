using NautyGraphs: active_words, _maybe_copy_active_words

function test_graphsets(A; mfacts)
    n, _ = size(A)
    for mf in mfacts
        g16 = Graphset{UInt16}(A, mf * cld(n, NautyGraphs.wordsize(UInt16)))
        @test g16 == A
        
        g32 = Graphset{UInt32}(A, mf * cld(n, NautyGraphs.wordsize(UInt32)))
        @test g32 == A
        @test g32 == g16
        @test hash(g32) == hash(g16)

        g64 = Graphset{UInt64}(A, mf * cld(n, NautyGraphs.wordsize(UInt64)))
        @test g64 == A
        @test g64 == g32
        @test hash(g64) == hash(g32)
    end
    return
end

@testset "graphset" begin
    ns = [1, 2, 5, 15, 16, 17, 31, 32, 33, 63, 64, 65, 500]
    As = [rand(rng, Bool, n, n) for n in ns]
    test_graphsets.(As; mfacts=1:3)

    gs1 = Graphset{UInt64}(3, 1)
    @test_throws BoundsError gs1[1, 4]

    gs2 = Graphset{UInt64}(3, 2)
    @test_throws BoundsError gs2[1, 4]

    A = [1 0 0; 1 1 0; 0 0 1]
    gs1 .= A
    gs2 .= A

    @test gs1 == gs2
    @test hash(gs1) == hash(gs2)

    NautyGraphs._rem_vertex!(gs1, 3)
    NautyGraphs._rem_vertex!(gs2, 1)

    @test gs1 != gs2
    @test hash(gs1) != hash(gs2)

    gs3 = copy(gs1)
    gs4 = copy(gs1)

    NautyGraphs.increase_padding!(gs4, 1)

    @test gs3 == gs4
    @test hash(gs3) == hash(gs4)
    @test gs3.words == collect(active_words(gs4))

    NautyGraphs.increase_padding!(gs4, 2)
    NautyGraphs.increase_padding!(gs4, 3)

    @test gs3 == gs4
    @test hash(gs3) == hash(gs4)
    @test collect(active_words(gs3)) == collect(active_words(gs4))
      
    gs5 = Graphset{UInt64}(3, 2)
    gs6 = Graphset{UInt64}(3, 2)

    NautyGraphs._rem_vertex!(gs5, 2)
    NautyGraphs._add_vertex!(gs5)

    @test gs5 == gs6
    @test hash(gs5) == hash(gs6)

    # graphsets of different order are not equal, also if the words of one are a prefix of the words of the other
    @test Graphset{UInt64}(5, 1) != Graphset{UInt64}(10, 1)
    @test Graphset{UInt64}(64, 1) != Graphset{UInt64}(128, 2)

    ### padding is added in-place, and the contents of all rows are preserved
    for W in (UInt8, UInt64), n in [0, 1, 5, 8, 9, 64, 65, 130]
        A = rand(rng, Bool, n, n)
        gs = Graphset{W}(A)
        reference = collect(gs)
        for Δm in (1, 3, 1)
            increase_padding!(gs, Δm)
            @test collect(gs) == reference
            @test length(gs.words) == gs.n * gs.m
        end
        @test gs == Graphset{W}(A)
    end

    # a non-positive increment leaves the graphset unchanged
    gs = Graphset{UInt64}(rand(rng, Bool, 20, 20))
    reference = collect(gs)
    increase_padding!(gs, 0)
    @test collect(gs) == reference
    @test length(gs.words) == gs.n * gs.m

    ### padding is removed in-place, and the contents of all rows are preserved
    for W in (UInt8, UInt16, UInt32, UInt64), n in [0, 1, 5, 8, 9, 64, 65, 130]
        A = rand(rng, Bool, n, n)
        mmin = cld(n, NautyGraphs.wordsize(W))
        gs = Graphset{W}(A, mmin + 3)
        reference = collect(gs)

        NautyGraphs.decrease_padding!(gs, 2)
        @test gs.m == mmin + 1
        @test collect(gs) == reference
        @test length(gs.words) == gs.n * gs.m
        @test gs == Graphset{W}(A, gs.m)

        NautyGraphs.minimize_padding!(gs)
        @test gs.m == mmin
        @test collect(gs) == reference
        @test gs == Graphset{W}(A)

        # adding padding and removing it again restores the original graphset
        increase_padding!(gs, 4)
        NautyGraphs.minimize_padding!(gs)
        @test gs.m == mmin
        @test collect(gs) == reference
    end

    # a graphset without padding is left unchanged, and removing more words than the padding is rejected
    gs = Graphset{UInt64}(rand(rng, Bool, 70, 70))
    reference = collect(gs)
    @test gs.m == 2
    @test_throws ArgumentError NautyGraphs.decrease_padding!(gs, 2)
    NautyGraphs.minimize_padding!(gs)
    NautyGraphs.minimize_padding!(gs)
    @test gs.m == 2
    @test collect(gs) == reference
    @test NautyGraphs.decrease_padding!(gs, 0) === gs

    ### unsorted or repeated indices are rejected before the graphset is modified
    gs = Graphset{UInt64}(rand(rng, Bool, 6, 6))
    reference = copy(gs.words)
    for inds in ([3, 1], [2, 2], [1, 3, 2])
        @test_throws ArgumentError NautyGraphs._rem_vertices!(gs, inds)
        @test gs.n == 6
        @test gs.words == reference
    end

    ### several vertices are removed at once by moving runs of columns
    for W in (UInt8, UInt16, UInt32, UInt64), n in [1, 5, 8, 9, 16, 17, 63, 64, 65, 100]
        A = rand(rng, Bool, n, n)
        for extra_m in (0, 2)
            inds = sort(randperm(rng, n)[1:rand(rng, 1:n)])
            keep = setdiff(1:n, inds)
            gs = Graphset{W}(A, cld(n, NautyGraphs.wordsize(W)) + extra_m)
            NautyGraphs._rem_vertices!(gs, inds)

            @test gs.n == length(keep)
            @test collect(gs) == A[keep, keep]
            # the columns that are no longer used have to be zero, because nauty and the hash function read them
            @test gs == Graphset{W}(A[keep, keep], gs.m)
        end
    end

    ### rows that fit in one word are packed by a separate method, for all removal patterns
    function test_singleword_removal(W, A, inds, m)
        n = size(A, 1)
        keep = setdiff(1:n, inds)
        gs = Graphset{W}(A, m)
        NautyGraphs._rem_vertices!(gs, inds)

        @test gs.n == length(keep)
        @test collect(gs) == A[keep, keep]
        # the words are compared directly, so that unused columns and padding words are checked to be zero
        @test gs.words == Graphset{W}(A[keep, keep], m).words
        return
    end
    for W in (UInt8, UInt16, UInt32, UInt64, UInt128)
        ws = NautyGraphs.wordsize(W)
        for n in (2, 3, ws ÷ 2, ws ÷ 2 + 1, ws - 1, ws), m in (1, 2)
            A = rand(rng, Bool, n, n)
            patterns = [collect(1:2:n), collect(2:2:n), collect(1:(n ÷ 2)), collect((n ÷ 2 + 1):n), collect(1:n),
                    (sort(randperm(rng, n)[1:rand(rng, 2:n)]) for _ in 1:10)...]
            for inds in patterns
                test_singleword_removal(W, A, inds, m)
            end
        end
    end
    # all removal patterns for a graphset with 8 vertices
    A = rand(rng, Bool, 8, 8)
    for W in (UInt8, UInt64), pattern in 0x00:0xff
        test_singleword_removal(W, A, findall(k -> isodd(pattern >> (k - 1)), 1:8), 1)
    end

    # the removal of several vertices at once agrees with the removal of the same vertices one by one
    for W in (UInt8, UInt64), n in (10, 70, 130)
        A = rand(rng, Bool, n, n)
        inds = sort(randperm(rng, n)[1:rand(rng, 1:(n ÷ 2))])
        bulk = Graphset{W}(A)
        NautyGraphs._rem_vertices!(bulk, inds)
        onebyone = Graphset{W}(A)
        for ind in reverse(inds)
            NautyGraphs._rem_vertex!(onebyone, ind)
        end
        @test bulk == onebyone
        @test collect(bulk) == collect(onebyone)
    end

    @testset "_maybe_copy_active_words" begin
        for W in (UInt16, UInt32, UInt64), n in [0, 1, 15, 16, 17, 63, 64, 65, 200]
            A = rand(rng, Bool, n, n)
            mmin = cld(n, NautyGraphs.wordsize(W))
            gs = Graphset{W}(A, mmin)

            # without padding words, `gset.words` itself is returned
            @test _maybe_copy_active_words(gs) === gs.words

            # with padding words, the result has the same content without the padding
            padded = Graphset{W}(A, 3 * mmin)
            @test padded == gs
            words = _maybe_copy_active_words(padded)
            @test length(words) == n * mmin
            @test words == gs.words
            n > 0 && @test words !== padded.words

            # the words and their order agree with `active_words`
            @test words == collect(active_words(padded))
            @test _maybe_copy_active_words(gs) == collect(active_words(gs))
        end

        # the padding that remains after a vertex removal is removed as well
        gs = Graphset{UInt64}(rand(rng, Bool, 80, 80))
        for _ in 1:70
            NautyGraphs._rem_vertex!(gs, 1)
        end
        @test gs.m > cld(gs.n, NautyGraphs.wordsize(UInt64))
        @test _maybe_copy_active_words(gs) == collect(active_words(gs))
        @test _maybe_copy_active_words(gs) == Graphset{UInt64}(collect(gs)).words
    end

    @testset "_copyblock!" begin
        # graphsets of equal word type have their own method, which copies whole words
        wordtypes = (UInt8, UInt16, UInt32, UInt64, UInt128)
        for (W, V) in zip(wordtypes, (UInt16, UInt32, UInt64, UInt128, UInt8))
            sametype = which(NautyGraphs._copyblock!, (Graphset{W}, Graphset{W}, Int))
            mixedtype = which(NautyGraphs._copyblock!, (Graphset{W}, Graphset{V}, Int))
            @test sametype != mixedtype
        end

        for W in wordtypes, V in (W, UInt32), n in (0, 1, 7, 8, 9, 65, 130), offset in (0, 1, 7, 8, 63, 64, 65)
            A = rand(rng, Bool, n, n)
            dest = Graphset{W}(offset + n + 3)
            @test NautyGraphs._copyblock!(dest, Graphset{V}(A), offset) === dest

            reference = zeros(Bool, offset + n + 3, offset + n + 3)
            reference[(offset + 1):(offset + n), (offset + 1):(offset + n)] = A
            @test collect(dest) == reference
            # no bit outside the block is set, including the inactive bits of each row
            @test sum(count_ones, dest.words; init=0) == sum(A)
        end
    end
end