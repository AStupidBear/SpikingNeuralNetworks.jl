# Partitions: several threads and processes

```@meta
CurrentModule = SNNModels
```

One network can be divided into **partitions**. Each one owns a part of the neurons of every population, with the synapses that end on
them, and runs on a thread of its own. The results are those of the serial run, bit for bit, for slices of at least 32 neurons. Partitions
need Julia 1.13.4 and SNNModels 2.8.

**Use them for one large network that should finish sooner.** For many small simulations, one process with one thread per simulation gives
more simulations per hour. The threaded loops of [Threads and multicore](threads.md) are the alternative for models that partitions do not support.

## Let the library choose

Start Julia with several threads (`julia -t 8`):

```julia
using SpikingNeuralNetworks
SNN.@load_units
E = SNN.IF(N = 4000, name = "E")
EE = SNN.SpikingSynapse(E, E, :ge; conn = (p = 0.05, μ = 0.2), delay_dist = SNN.SNNModels.Uniform(1ms, 3ms))
input = SNN.Stimulus(SNN.PoissonFixed(rate = 2kHz), E, :ge)
model = SNN.compose(; E, EE, input, silent = true)

advice = SNN.advise(model)                      # `plastic = true` for train!
SNN.sim!(model, 1s; parallel = advice)
```

`advise` runs copies of the model serially and with 2, 4, 8, ... partitions. Its report says how many threads the model can use, whether Julia has
too few or too many, and why a model cannot be partitioned.

`parallel = :auto` does the same inside `sim!` and `train!`. Runs that are expected to take less than 10 s stay serial.

## Choose by hand

```julia
SNN.sim!(model, 1s; parallel = 4)               # four partitions on four threads
SNN.train!(model, 1s; parallel = 4)
```

The model, its records and its clock are as after a serial run. If the partitions do not support a part of the model, a warning names it and
the run is serial.

| Keyword | Value | Effect |
|---|---|---|
| `parallel` | `:off` (default), a number, `:auto`, an advice | number of partitions |
| `exchange` | `:in_step` | the partitions exchange their spikes in every step; any delay |
|  | `:block` | once per smallest delay: faster; every synapse needs a delay |
| `streams` | `:replay` (default) | the random numbers of the serial run, all drawn in every partition |
|  | `:independent` | each partition draws the noise of its own neurons: faster, other spikes, the same statistics |

With random input to every neuron (`PoissonStimulus`, `CurrentNoise`), `:replay` can cost more than the partitions save. Use `:independent`
then; the results are reproducible for a seed and a number of partitions.

## Several runs of one model

`sim!(model, ...; parallel = n)` divides the model and joins it again at every call. Keep the partitions for a simulation in many pieces:

```julia
using Random
Random.seed!(1)                                 # before `partition`, which takes the random stream
pm = SNN.SNNModels.partition(model, 4; dt = 0.125ms)
for _ in 1:10
    SNN.sim!(pm, 100ms)
end
SNN.gather!(pm)                                 # the state is back in `model`
```

Until `gather!`, the original model cannot be simulated or saved. With `exchange = :block` the duration of every run must be a multiple of the
exchange period.

## Several nodes

With MPI every process builds its part of one model. Only the first process holds the model:

<!-- norun -->
```julia
using SNNModels, MPI                            # mpirun -n 2 julia -t 40 script.jl
transport = mpi_transport()
model = MPI.Comm_rank(MPI.COMM_WORLD) == 0 ? build_model() : nothing    # `build_model`: a function of yours
pm = SNNModels.partition(model, 80; dt = 0.125ms, exchange = :block, streams = :independent, transport)
sim!(pm, 10s)
gather!(pm)                                     # the model of the first process has the state and the records
```

## Perturbations

A `perturbation!` runs in every partition, with the neurons of that partition. Declare with `LocalPerturbation` that it treats each neuron by
itself:

```julia
hyperpolarise = SNN.LocalPerturbation((; P, t, _...) -> (100 <= t < 200 && (P[1].v .-= 0.1f0)))
SNN.sim!(model, 300ms; parallel = 4, perturbation! = hyperpolarise)
```

`perturbation_tests` runs several named perturbations of one model, one after the other or at the same time.

## Your own populations and rules

The meaning of the fields of a new population is found by building it with other numbers of neurons. If a field can be read in two ways, an
`ArgumentError` names it: declare it with [`partition_layout`](@ref), whose docstring also lists what cannot be detected.

## Limits

- Not supported: `HetRec` and the FORCE connections. With `exchange = :block` also synapses without delay, rate connections and turnover rules.
- Give the simulation its own cores: the partitions wait for the slowest one.
- When more tasks wait than Julia has threads, a partition can take one of them, and the run waits until this task ends.
- `Ctrl-C` stops a run of the main task. Stop a run in a task of its own with `schedule(task, InterruptException(); error = true)`.

## API

```@autodocs
Modules = [SNNModels]
Private = false
Pages   = ["partition/advice/advice.jl", "partition/advice/machine.jl", "partition/advice/report.jl", "partition/advice/timings.jl",
           "partition/arrival_state.jl", "partition/balanced_stimulus.jl", "partition/barrier.jl", "partition/build.jl",
           "partition/checks/identifiers.jl", "partition/checks/local_perturbation.jl", "partition/checks/refusals.jl",
           "partition/checks/shared_objects.jl", "partition/checks/slices.jl", "partition/checks/targets.jl", "partition/clock.jl",
           "partition/component_monitors.jl", "partition/correspondence.jl", "partition/exchange.jl", "partition/fire_log.jl",
           "partition/gather_block.jl", "partition/gather.jl", "partition/gather_parameters.jl", "partition/layout/connections.jl",
           "partition/layout/dispatcher.jl", "partition/layout/guards.jl", "partition/layout/inference.jl",
           "partition/layout/populations.jl", "partition/layout/refusals.jl", "partition/layout/roles.jl", "partition/layout/stimuli.jl",
           "partition/layout/synapse_models.jl", "partition/merging.jl", "partition/model.jl", "partition/monitors.jl",
           "partition/neurons.jl", "partition/parallel.jl", "partition/partition.jl", "partition/perturbation/call.jl",
           "partition/perturbation/conditions.jl", "partition/perturbation/declaration.jl", "partition/perturbation/fingerprint.jl",
           "partition/private_stimuli.jl", "partition/processes.jl", "partition/progress.jl", "partition/random_populations.jl",
           "partition/records.jl", "partition/runner.jl", "partition/slicing_connections.jl", "partition/slicing.jl",
           "partition/slicing_rates.jl", "partition/slicing_receptors.jl", "partition/slicing_stimuli.jl", "partition/streams.jl",
           "partition/threads.jl", "partition/transport.jl", "partition/turnover.jl", "partition/value_exchange.jl"]
```

### Errors and roles of the fields

```@docs
SNNModels.ConditionError
SNNModels.FieldRole
SNNModels.SendsSpikes
SNNModels.NoDraws
```
