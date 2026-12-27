@safetestset "EnzymeCore extension: searches are inactive" begin
    using FindFirstFunctions, Enzyme, Test

    function interp(u, knots, x)
        i0 = searchsorted_last(KIND_BINARY_BRACKET, knots, x)
        i = clamp(i0, 1, length(knots) - 1)
        w = (x - knots[i]) / (knots[i + 1] - knots[i])
        return (1 - w) * u[i] + w * u[i + 1]
    end

    knots = collect(0.0:0.5:10.0)
    u = sin.(knots)
    x = 3.3

    iref = searchsorted_last(KIND_BINARY_BRACKET, knots, x)
    wref = (x - knots[iref]) / (knots[iref + 1] - knots[iref])

    @testset "reverse mode, gradient w.r.t. the knot values" begin
        du = zero(u)
        Enzyme.autodiff(Reverse, interp, Active, Duplicated(u, du), Const(knots), Const(x))
        expected = zero(u)
        expected[iref] = 1 - wref
        expected[iref + 1] = wref
        @test du ≈ expected
    end

    @testset "reverse mode, derivative w.r.t. the query point" begin
        # The search runs on the active input `x`; only the linear weight
        # contributes, with slope (u[i+1] - u[i]) / h.
        dx = Enzyme.autodiff(Reverse, interp, Active, Const(u), Const(knots), Active(x))[1][3]
        @test dx ≈ (u[iref + 1] - u[iref]) / (knots[iref + 1] - knots[iref])
    end

    @testset "forward mode agrees" begin
        dx = Enzyme.autodiff(Forward, interp, Duplicated, Const(u), Const(knots), Duplicated(x, 1.0))[1]
        @test dx ≈ (u[iref + 1] - u[iref]) / (knots[iref + 1] - knots[iref])
    end

    @testset "batched and equality searches accept the rule" begin
        function g(u, knots, xs)
            idx = similar(xs, Int)
            searchsortedlast!(idx, knots, xs)
            j = findfirstsortedequal(knots[3], knots)
            return sum(u) + zero(eltype(u)) * (idx[1] + something(j, 0))
        end
        xs = [0.7, 2.2, 9.1]
        du = zero(u)
        Enzyme.autodiff(Reverse, g, Active, Duplicated(u, du), Const(knots), Const(xs))
        @test all(==(1.0), du)
    end

    @testset "SearchProperties, Auto, and Guesser are inactive" begin
        @test Enzyme.EnzymeCore.EnzymeRules.inactive_type(SearchProperties{Float64})
        @test Enzyme.EnzymeCore.EnzymeRules.inactive_type(Auto{Float64})
        @test Enzyme.EnzymeCore.EnzymeRules.inactive_type(Guesser{Vector{Float64}})
        @test Enzyme.EnzymeCore.EnzymeRules.inactive_type(GuesserHint{Guesser{Vector{Float64}}})

        struct _SearchHolder{U, T, P}
            u::U
            t::T
            props::P
            guesser::Guesser{T}
            kind::StrategyKind
        end

        function holder_interp(u, knots, x)
            props = SearchProperties(knots)
            kind = Auto(knots, props).kind
            guesser = Guesser(knots)
            h = _SearchHolder(u, knots, props, guesser, kind)
            hint = h.guesser(x)
            i0 = searchsorted_last(Auto(h.props), h.t, x, hint)
            i = clamp(i0, 1, length(h.t) - 1)
            h.guesser.idx_prev[] = i
            w = (x - h.t[i]) / (h.t[i + 1] - h.t[i])
            return (1 - w) * h.u[i] + w * h.u[i + 1]
        end

        du = zero(u)
        Enzyme.autodiff(Reverse, holder_interp, Active, Duplicated(u, du), Const(knots), Const(x))
        expected = zero(u)
        expected[iref] = 1 - wref
        expected[iref + 1] = wref
        @test du ≈ expected

        dknots = zero(knots)
        Enzyme.autodiff(Reverse, holder_interp, Active, Const(u), Duplicated(knots, dknots), Const(x))
        hstep = knots[iref + 1] - knots[iref]
        slope = (u[iref + 1] - u[iref]) / hstep
        expected_k = zero(knots)
        expected_k[iref] = slope * (wref - 1)
        expected_k[iref + 1] = -slope * wref
        @test dknots ≈ expected_k

        dx_rev = Enzyme.autodiff(Reverse, holder_interp, Active, Const(u), Const(knots), Active(x))[1][3]
        @test dx_rev ≈ slope

        dx_fwd = Enzyme.autodiff(Forward, holder_interp, Duplicated, Const(u), Const(knots), Duplicated(x, 1.0))[1]
        @test dx_fwd ≈ slope
    end
end
