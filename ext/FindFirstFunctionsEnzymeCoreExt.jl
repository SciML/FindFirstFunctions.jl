module FindFirstFunctionsEnzymeCoreExt

using FindFirstFunctions
using EnzymeCore: EnzymeRules

# Search metadata and strategy objects carry only discrete search hints or
# precomputed lookup constants (e.g. `first_val`, `inv_step` in
# `SearchProperties{T}`), never derivative-carrying values.
EnzymeRules.inactive_type(::Type{<:SearchProperties}) = true
EnzymeRules.inactive_type(::Type{<:SearchStrategy}) = true
EnzymeRules.inactive_type(::Type{<:Guesser}) = true

for f in (
        searchsorted_last, searchsorted_first,
        searchsortedlast!, searchsortedfirst!, searchsortedrange,
        findequal, findfirstequal, findfirstsortedequal,
        looks_linear, strategy_kind,
    )
    @eval EnzymeRules.inactive(::typeof($f), args...; kwargs...) = nothing
end

EnzymeRules.inactive(::Type{<:SearchProperties}, args...; kwargs...) = nothing
EnzymeRules.inactive(::Type{<:SearchStrategy}, args...; kwargs...) = nothing
EnzymeRules.inactive(::Guesser, args...; kwargs...) = nothing

end
