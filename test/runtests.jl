using SpikingNeuralNetworks
using Test
using Random

@testset "SpikingNeuralNetworks" begin
    # every exported name of the umbrella module is defined
    @test isempty([n for n in names(SpikingNeuralNetworks) if !isdefined(SpikingNeuralNetworks, n)])
    @test SNN.raster! === SNNPlots.raster!
    @test SNN.modelcopy === SNNModels.modelcopy
    # Tripod names of SNNModels 2.1.0 / 2.2.0
    @test SNN.TripodPaper === SNNModels.TripodPaper
    @test :TripodPaper in names(SpikingNeuralNetworks)
    @test SNN.PaperScheme === SNNModels.PaperScheme
    @test SNN.TripodDendSynapseMouse === SNNModels.TripodDendSynapseMouse
    @test SNN.distal_proximal === SNNModels.distal_proximal
    @test SNN.TripodPaper(N = 3) isa SNNModels.Tripod
    # Multipod names of SNNModels 2.3.0
    for name in (:Multipod, :MultipodParameter, :MultipodPaper, :declare_multipod, :set_dendrite_length!)
        @test name in names(SpikingNeuralNetworks)
        @test getfield(SNN, name) === getfield(SNNModels, name)
    end
    @test SNN.Multipod(N = 2, param = SNN.MultipodParameter(ds = [300 * SNN.um, 200 * SNN.um, 100 * SNN.um])) isa SNNModels.Multipod{3}
    # Partitions of SNNModels 2.8.0
    @testset "partitions" begin
        for name in (:advise, :ModelAdvice, :PartitionedModel, :run_partitioned!, :gather!, :merge_records!, :merged_weights,
                     :min_delay_steps, :mpi_transport, :partition_layout, :PartitionLayout, :LocalPerturbation,
                     :perturbation_tests, :shuffle_targets!)
            @test name in names(SpikingNeuralNetworks)
            @test getfield(SNN, name) === getfield(SNNModels, name)
        end
        # a partitioned run gives the spikes and voltages of the serial run bit for bit
        function run_network(parallel)
            Random.seed!(1)
            E = SNN.IF(N = 128, name = "E")
            EE = SNN.SpikingSynapse(E, E, :ge; conn = (p = 0.2, μ = 0.5))
            input = SNN.Stimulus(SNN.PoissonFixed(rate = 2SNN.kHz), E, :ge)
            model = SNN.compose(; E, EE, input, silent = true)
            SNN.monitor!(E, [:fire])
            SNN.sim!(model, 200SNN.ms; parallel)
            return SNN.spiketimes(E), copy(E.v)
        end
        serial = run_network(:off)
        @test sum(length, serial[1]) > 0
        @test run_network(min(2, Threads.nthreads())) == serial
    end
    # PoissonPopulation (SNNModels 2.6.0) and the silent, unexported alias `Poisson`
    @testset "PoissonPopulation" begin
        @test SNN.Poisson === SNN.PoissonPopulation
        @test :PoissonPopulation in names(SpikingNeuralNetworks)
        @test :Poisson ∉ names(SpikingNeuralNetworks)
        for ctor in (SNN.PoissonPopulation, SNN.Poisson)
            P = ctor(N = 10, param = SNN.PoissonParameter(10SNN.Hz))
            E = SNN.IF(N = 10)
            model = SNN.compose(; P, E, silent = true)
            SNN.monitor!(P, [:fire])
            SNN.sim!(model, 100SNN.ms)
            @test P isa SNNModels.PoissonPopulation
        end
    end
end
