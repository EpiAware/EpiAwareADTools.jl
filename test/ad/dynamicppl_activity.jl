@testitem "dynamicppl_runtime_activity sets runtime activity on a mode" tags = [
    :ad, :enzyme, :enzyme_forward, :enzyme_reverse,
] begin
    using Enzyme: Enzyme
    using EpiAwareADTools: dynamicppl_runtime_activity

    runtime_activity = Enzyme.EnzymeCore.runtime_activity
    for mode in (Enzyme.Forward, Enzyme.Reverse)
        relaxed = dynamicppl_runtime_activity(mode)
        @test !runtime_activity(mode)
        @test runtime_activity(relaxed)
        @test relaxed === Enzyme.set_runtime_activity(mode)
    end
end
