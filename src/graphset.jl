"""
    Graphset{W}

A graphset is a special bit matrix used to represent the adjacency matrix 
of a nauty graph in dense format. For a graph on `n` vertices, the graphset
contains `n*m` "words", i.e. unsigned integers that contain the bits of 
the adjacency matrix, where `m` is the number of words per vertex.

The organization of words is as follows:
```
   ------------ m words per vertex ----->  
   | 0x00000000, 0x00000000, 0x00000000, ...  
 n | 0x00000000, 0x00000000, 0x00000000, ...  
   | 0x00000000, 0x00000000, 0x00000000, ...  
   v
```
"""
mutable struct Graphset{W<:Unsigned} <: AbstractMatrix{Bool}
    words::Vector{W}
    n::Int
    m::Int

    function Graphset{W}(n::Integer, m=cld(n, wordsize(W))) where {W}
        if n > m * wordsize(W)
            throw(ArgumentError("Not enough words to hold n=$n vertices. Increase m or use a larger word type."))
        end
        words = zeros(W, n*m)
        return new{W}(words, n, m)
    end
end
function Graphset{W}(A::AbstractMatrix, m=cld(size(A,1), wordsize(W))) where {W}
    n1, n2 = size(A)
    n1 == n2 || throw(ArgumentError("Adjacency / distance matrices must be square"))
    gset = Graphset{W}(n1, m)
    gset .= A
    return gset
end
Graphset(args...) = Graphset{UInt}(args...)

Base.size(gset::Graphset) = (gset.n, gset.n)
Base.IndexStyle(::Type{Graphset}) = IndexCartesian()
Base.similar(gset::Graphset{W}) where {W} = Graphset{W}(gset.n, gset.m)

Base.hash(gset::Graphset, h::UInt) = _graphsethash(gset, h)
@generated function _graphsethash(gset::Graphset{W}, h::UInt) where {W}
    return quote hashlong = @ccall $(libnauty(W)).hashgraph(
        gset.words::Ref{W},
        gset.m::Cint,
        gset.n::Cint,
        reinterpret(Clong, h)::Clong)::Clong 
        return reinterpret(UInt, hashlong)
    end
end

Base.sum(g::Graphset{W}; kwargs...) where {W} = g.n > 0 ? sum(count_ones, active_words(g); kwargs...) : zero(W)

# Return the active words as a contiguous vector, row by row.
# `gset.words` itself is returned when there is no excess padding, so the result aliases `gset`
# unless padding had to be dropped, and must not be mutated.
@inline function _maybe_copy_active_words(gset::Graphset{W}) where {W}
    m = cld(gset.n, wordsize(W))
    m == gset.m && return gset.words
    words = Vector{W}(undef, gset.n * m)
    for i in Base.OneTo(gset.n)
        copyto!(words, (i - 1) * m + 1, gset.words, (i - 1) * gset.m + 1, m)
    end
    return words
end

@inline function active_words(gset::Graphset{W}) where {W}
    # Return the words actually used for representing the matrix, without any unnecessary padding
    m_eff = cld(gset.n, wordsize(W))
    return (gset.words[(i - 1) * gset.m + j] for i in 1:gset.n for j in 1:m_eff)
end
# if both graphsets have the same word type, we can directly compare words; otherwise, we fall back to elementwise compare
# `zip` stops at the shorter side, so graphsets of differing order have to be rejected up front
Base.:(==)(gs1::Graphset{W}, gs2::Graphset{W}) where {W} =
    gs1.n == gs2.n && all(w1 == w2 for (w1, w2) in zip(active_words(gs1), active_words(gs2)))

function Base.copy!(dest::Graphset, src::Graphset)
    dest.n = src.n
    dest.m = src.m
    copy!(dest.words, src.words)
    return dest
end
function Base.copy(gset::Graphset)
    out = similar(gset)
    copyto!(out.words, gset.words)
    return out
end

@inline wordtype(::Graphset{W}) where {W} = W
@inline wordsize(u::Unsigned) = 8 * sizeof(u)
@inline wordsize(T::Type{<:Unsigned}) = 8 * sizeof(T)
@inline wordsize(::Graphset{W}) where {W} = wordsize(W)
@inline logwordsize(::Type{UInt8}) = 3
@inline logwordsize(::Type{UInt16}) = 4
@inline logwordsize(::Type{UInt32}) = 5
@inline logwordsize(::Type{UInt64}) = 6
@inline logwordsize(::Type{UInt128}) = 7
@inline logwordsize(::Graphset{W}) where {W} = logwordsize(W)

@inline mod1pow2(p2, x) = 1 + (x - 1) & (p2 - 1)
@inline divlogpow2(lp2, x) = x >> lp2

@inline function bitaddress(gset::Graphset, i, j)
    ws = wordsize(gset)
    lws = logwordsize(gset)
    wordidx = (i - 1) * gset.m + 1 + divlogpow2(lws, (j - 1))
    bitidx = mod1pow2(ws, j)
    return wordidx, bitidx
end

@inline function getbit(word::W, i::Integer) where {W<:Unsigned}
    ws = wordsize(W)
    @boundscheck checkindex(Bool, Base.OneTo(ws), i) || throw(BoundsError(word, i))
    mask = one(W) << (ws - i)
    return (mask & word) != zero(W)
end

@inline function setbit(word::W, x::Bool, i::Integer) where {W<:Unsigned}
    ws = wordsize(W)
    @boundscheck checkindex(Bool, Base.OneTo(ws), i) || throw(BoundsError(word, i))
    mask = one(W) << (ws - i)
    return ifelse(x, word | mask, word & ~mask)
end

@inline function Base.getindex(gset::Graphset, inds::Vararg{Int,2})
    i, j = inds
    @boundscheck checkbounds(gset, i, j)
    wordidx, bitidx = bitaddress(gset, i, j)
    word = gset.words[wordidx]
    return getbit(word, bitidx)
end

@inline function Base.setindex!(gset::Graphset, x, inds::Vararg{Int,2})
    i, j = inds
    @boundscheck checkbounds(gset, i, j)
    wordidx, bitidx = bitaddress(gset, i, j)
    gset.words[wordidx] = setbit(gset.words[wordidx], convert(Bool, x), bitidx)
    return gset
end

function increase_padding!(gset::Graphset{W}, Δm::Integer=1) where {W}
    Δm > 0 || return gset

    oldm = gset.m
    gset.m += Δm
    resize!(gset.words, gset.n * gset.m)

    # Spreading the rows apart in place has to run back to front, so that a row is only ever moved
    # into space its successor has already vacated.
    for i in gset.n:-1:1
        copyto!(gset.words, (i - 1) * gset.m + 1, gset.words, (i - 1) * oldm + 1, oldm)
        fill!(view(gset.words, ((i - 1) * gset.m + oldm + 1):(i * gset.m)), zero(W))
    end
    return gset
end
function decrease_padding!(gset::Graphset{W}, Δm::Integer=1) where {W}
    Δm > 0 || return gset
    newm = gset.m - Δm
    if newm < cld(gset.n, wordsize(W))
        throw(ArgumentError("Cannot drop $Δm words of padding: n=$(gset.n) needs at least " *
                "$(cld(gset.n, wordsize(W))) word(s) per vertex."))
    end

    oldm = gset.m
    gset.m = newm
    # Closing the gaps between rows in place has to run front to back, so that a row is only ever
    # moved into space its predecessor has already vacated.
    for i in Base.OneTo(gset.n)
        copyto!(gset.words, (i - 1) * newm + 1, gset.words, (i - 1) * oldm + 1, newm)
    end

    newlength = gset.n * newm
    if 2 * newlength < length(gset.words)
        # `resize!` hands back the length but keeps the buffer, so a large drop gets a new array
        gset.words = gset.words[Base.OneTo(newlength)]
    else
        resize!(gset.words, newlength)
    end
    return gset
end

# Drop the padding that is not needed to hold `gset.n` vertices.
minimize_padding!(gset::Graphset{W}) where {W} = decrease_padding!(gset, gset.m - cld(gset.n, wordsize(W)))

# Bit ranges within a row of `m` words are addressed by a zero-based position counted from the most
# significant bit of the row's first word, which is the order `bitaddress` lays a vertex out in.
@inline _topmask(::Type{W}, len::Integer) where {W} = typemax(W) << (wordsize(W) - len)

# Read the `len <= wordsize(W)` bits at `pos`, returned aligned to the top of a word.
@inline function _readbits(words::Vector{W}, base::Integer, pos::Integer, len::Integer) where {W}
    ws = wordsize(W)
    idx = base + divlogpow2(logwordsize(W), pos) + 1
    offset = pos & (ws - 1)
    bits = words[idx] << offset
    if offset + len > ws
        bits |= words[idx + 1] >> (ws - offset)
    end
    return bits & _topmask(W, len)
end

# Write the top `len <= wordsize(W)` bits of `bits` at `pos`, leaving the surrounding bits alone.
@inline function _writebits!(words::Vector{W}, base::Integer, pos::Integer, len::Integer, bits::W) where {W}
    ws = wordsize(W)
    idx = base + divlogpow2(logwordsize(W), pos) + 1
    offset = pos & (ws - 1)
    mask = _topmask(W, len) >> offset
    words[idx] = (words[idx] & ~mask) | ((bits >> offset) & mask)
    if offset + len > ws
        tailmask = _topmask(W, offset + len - ws)
        words[idx + 1] = (words[idx + 1] & ~tailmask) | ((bits << (ws - offset)) & tailmask)
    end
    return
end

# Move `len` bits of a row from `from` to the earlier position `to`. Each chunk is read before it is
# written, so the two ranges may overlap. The first chunk ends on a word boundary of the destination,
# so every later chunk writes a single word, and all but the last overwrite it whole.
@inline function _movebits!(words::Vector{W}, base::Integer, from::Integer, to::Integer, len::Integer) where {W}
    from == to && return
    ws = wordsize(W)
    chunk = min(len, ws - (to & (ws - 1)))
    _writebits!(words, base, to, chunk, _readbits(words, base, from, chunk))
    from += chunk
    to += chunk
    len -= chunk

    idx = base + divlogpow2(logwordsize(W), to) + 1
    while len >= ws
        words[idx] = _readbits(words, base, from, ws)
        idx += 1
        from += ws
        to += ws
        len -= ws
    end
    len > 0 && _writebits!(words, base, to, len, _readbits(words, base, from, len))
    return
end

# Read `wordsize(W)` bits of a row at `pos`, aligned to the top of a word. Only the first `nwords`
# words of the row are read, and everything past them reads as zero.
@inline function _readtail(words::Vector{W}, base::Integer, nwords::Integer, pos::Integer) where {W}
    ws = wordsize(W)
    k = divlogpow2(logwordsize(W), pos)
    offset = pos & (ws - 1)
    bits = k < nwords ? words[base + k + 1] << offset : zero(W)
    if offset > 0 && k + 1 < nwords
        bits |= words[base + k + 2] >> (ws - offset)
    end
    return bits
end

# Shift everything from position `from` to the end of the row's first `nwords` words to the earlier
# position `to`, and fill the end of the row with zeros. Each destination word is assembled from at
# most two source words and stored once, which is a left shift of a multiword integer.
@inline function _shifttail!(words::Vector{W}, base::Integer, nwords::Integer, from::Integer, to::Integer) where {W}
    from == to && return
    ws = wordsize(W)
    first = divlogpow2(logwordsize(W), to)
    first < nwords || return
    offset = to & (ws - 1)
    # the first destination word keeps the bits in front of `to`
    keep = ~(typemax(W) >> offset)
    words[base + first + 1] = (words[base + first + 1] & keep) | (_readtail(words, base, nwords, from) >> offset)
    from += ws - offset
    for k in (first + 1):(nwords - 1)
        words[base + k + 1] = _readtail(words, base, nwords, from)
        from += ws
    end
    return
end

# Pack the columns selected by `keep` to the front of every row of a graphset whose columns all sit
# in the first word of a row, and clear the rest of that word. Each step moves the bits that still
# have to travel an odd multiple of `2^step` columns by `2^step`. Which bits those are depends only on
# `keep`, so a step is the same shift and mask applied to every row, however many columns go.
# This is the parallel-suffix compression of Warren, Hacker's Delight (2nd ed.), section 7-4,
# mirrored to pack toward the most significant bit.
function _compresscolumns!(gset::Graphset{W}, keep::W) where {W}
    words, n, m = gset.words, gset.n, gset.m
    for i in Base.OneTo(n)
        words[(i - 1) * m + 1] &= keep
    end

    # marks the columns that have a removed column in front of them
    blocked = ~keep >> 1
    for step in 0:(logwordsize(W) - 1)
        iszero(blocked) && break
        # after the prefix XOR a bit is set if an odd number of marked columns lie in front of it
        odd = blocked
        for k in 0:(logwordsize(W) - 1)
            odd ⊻= odd >> (1 << k)
        end
        moving = odd & keep
        distance = 1 << step
        keep = (keep ⊻ moving) | (moving << distance)
        if moving != zero(W)
            for i in Base.OneTo(n)
                idx = (i - 1) * m + 1
                moved = words[idx] & moving
                words[idx] = (words[idx] ⊻ moved) | (moved << distance)
            end
        end
        blocked &= ~odd
    end
    return gset
end

# Copy `src` into the diagonal block of `dest` starting at row and column `offset`, which is assumed
# to be zero. Going through whole words is what makes this cheaper than a bit-by-bit broadcast.
# The bound on `W` is required: without it, the method for graphsets of any word types below is the
# more specific one, and this method is never called.
function _copyblock!(dest::Graphset{W}, src::Graphset{W}, offset::Integer) where {W<:Unsigned}
    ws = wordsize(W)
    for i in Base.OneTo(src.n)
        destbase = (offset + i - 1) * dest.m
        srcbase = (i - 1) * src.m
        position = 0
        while position < src.n
            chunk = min(src.n - position, ws)
            _writebits!(dest.words, destbase, offset + position, chunk,
                    _readbits(src.words, srcbase, position, chunk))
            position += chunk
        end
    end
    return dest
end
# word types can differ, in which case there is nothing to copy word by word
function _copyblock!(dest::Graphset, src::Graphset, offset::Integer)
    dest[(offset + 1):(offset + src.n), (offset + 1):(offset + src.n)] .= src
    return dest
end

function _add_vertices!(gset::Graphset{W}, n::Integer) where {W} # TODO think of a better name
    increase_padding!(gset, cld(gset.n + n, wordsize(gset)) - gset.m)
    oldlength = length(gset.words)
    resize!(gset.words, oldlength + n * gset.m)
    fill!(view(gset.words, (oldlength + 1):length(gset.words)), zero(W))
    gset.n += n
    return gset
end
_add_vertex!(gset::Graphset) = _add_vertices!(gset, 1)

function _rem_vertices!(gset::Graphset{W}, inds) where {W}
    nrv = length(inds)
    # checked before anything is mutated, so that bad indices cannot leave a half-shifted graphset
    issorted(inds, lt=<=) || throw(ArgumentError("indices must be unique and sorted"))

    nold = gset.n
    deleteat!(gset.words, Iterators.flatten(1+(i-1)*gset.m:i*gset.m for i in inds))
    gset.n -= nrv

    n, m, ws = gset.n, gset.m, wordsize(W)
    # the words of a row that held columns before the removal; the padding behind them is zero
    nwords = cld(nold, ws)
    if nwords == 1 && nrv > 1
        # One word per row is packed in a fixed number of steps, where moving runs costs a step per
        # run. A single column is left to the shift below, which needs one step.
        keep = _topmask(W, nold)
        for ind in inds
            keep &= ~(one(W) << (ws - ind))
        end
        return _compresscolumns!(gset, keep)
    end
    for i in Base.OneTo(n)
        # The surviving columns form runs between the removed ones. Moving each run straight to where
        # it belongs costs one pass over the row, where shifting once per removed column costs `nrv`.
        base = (i - 1) * m
        written = 0
        previous = 0
        for ind in inds
            runlength = ind - previous - 1
            if runlength > 0
                _movebits!(gset.words, base, previous, written, runlength)
                written += runlength
            end
            previous = ind
        end
        # The last run is shifted together with the padding behind it, which leaves zeros in the
        # columns the runs vacated, so that padding never reaches nauty.
        _shifttail!(gset.words, base, nwords, previous, written)
    end
    return gset
end
_rem_vertex!(gset::Graphset, i::Integer) = _rem_vertices!(gset, (i,))