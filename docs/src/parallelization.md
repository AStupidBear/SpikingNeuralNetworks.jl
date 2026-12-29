# Parallelization

```@meta
CurrentModule = SNNModels
```

One network can run on several threads of a machine, and on several machines. The library divides it into **partitions**, one per thread. The
results are those of the serial run, bit for bit.

**Use it for one large network that should finish sooner.** For many small simulations (parameter search, repeats), start one process with one
thread per simulation: this gives more simulations per hour.

Which protocol is fastest for which model, with measured times, is on [Model performance](model_performance.md).

## Switch it on

Start Julia with several threads, `julia -t 8`, and let the library choose:

```julia
using SpikingNeuralNetworks
SNN.@load_units

function network()
    E = SNN.IF(N = 4000, name = "E")
    delay_dist = SNN.SNNModels.Uniform(1ms, 3ms)
    EE = SNN.SpikingSynapse(E, E, :ge; conn = (p = 0.05, μ = 0.2), delay_dist)
    input = SNN.Stimulus(SNN.PoissonFixed(rate = 2kHz), E, :ge)
    return SNN.compose(; E, EE, input, silent = true)
end

model = network()
advice = SNN.advise(model)                      # `plastic = true` if you will call train!
SNN.sim!(model, 1s; parallel = advice)
```

The keyword `parallel` of `sim!` and `train!` takes:

| Value | Effect |
|:---|:---|
| `:off` (default) | serial run |
| a number, `parallel = 4` | four partitions on four threads |
| an advice, `parallel = advice` | the numbers that `advise` found |
| `:auto` | measures by itself, once per model; runs that are expected to take less than 10 s stay serial |

The model, its records, its clock and its random stream are afterwards as after a serial run. If the partitions do not support a part of the
model, a warning names it and the run is serial.

## How it works

Every partition owns a part of the neurons of each population, **with all the synapses that end on them**. It updates its neurons, delivers
their input and changes their weights alone, in its own memory. The partitions pass each other one thing only: the numbers of the
neurons that fired.

![Memory of two partitions and the spikes that they exchange](assets/parallelization/memory.svg)

*What each partition keeps. A partition writes its spikes in its outbox and reads the spikes of all partitions.*

- **The input of a neuron is computed in one place**, because all its synapses are in its partition. No two threads write to the same neuron.
- **Plasticity needs no other message.** Each partition computes the presynaptic traces that it needs from the spikes that it reads. This costs
  memory: one copy of the presynaptic traces per partition.
- **The partitions wait for each other when they exchange spikes.** How often this happens is the difference between the two protocols.

## The two protocols: `:in_step` and `:block`

### `:in_step`: exchange in every step

![Timeline of two partitions that exchange spikes in every step](assets/parallelization/in_step.svg)

*N: update of the neurons. S: input and learning. Red: all partitions wait and exchange their spikes.*

In every time step the partitions update their neurons, wait for each other, read the spikes, and deliver them. A spike is known everywhere in the step
in which it is fired, so any delay is possible, also none. At `dt = 0.125ms` the partitions meet 8000 times per simulated second.

### `:block`: exchange once per delay

![Timeline of two partitions that exchange spikes once per block of four steps](assets/parallelization/block.svg)

*All delays are at least D = 4 steps. The spike of step 2 is read after the block and waits for the rest of its delay.*

A spike has no effect before its delay has passed, so the others need not hear of it at once. If every delay is at least `D` steps, the
partitions run `D` steps alone and then exchange the spikes of all of them. With a delay of 1 ms and `dt = 0.125ms` this is once per 8 steps. The spikes
arrive at the same time as in the serial run.

`:block` gains twice: there are fewer meetings, and the partitions wait less in each step, because fast and slow steps
average out within a block.

## Which protocol to use

**Use `:block` if the model allows it, and `:in_step` for the rest.** `advise` and `:auto` choose this way. They also take `:in_step` for a run with
a progress bar (`pbar = true`) or a `perturbation!`.

| | `:in_step` | `:block` |
|:---|:---|:---|
| Delays | any, also none | every synapse needs a delay of at least one step |
| Exchange | every step | once per smallest delay |
| Plasticity (STDP, voltage, short-term), normalization | yes | yes |
| Turnover of synapses, connections of rate units | yes | no |
| `perturbation!` | yes, with `LocalPerturbation` | no |
| Several processes (MPI) | possible, but one message per step | yes, the mode to use |
| Model that has already run, with spikes in flight | yes | no: keep the partitions, see [Several runs](#Several-runs-of-one-model) |

How much `:block` gains depends on how much work lies between two meetings:

| Your model | Gain of `:block` over `:in_step` |
|:---|:---|
| small network, or many threads for its size | large: up to 1.7 times faster. `:in_step` can be slower than the serial run |
| many inputs per neuron with STDP | 1.2 to 1.3 times faster |
| large network, about 100 inputs per neuron | small: 0 to 6 % on 8 threads, 4 to 17 % on 16 |
| no delay | `:block` is not possible |

The length of the delay matters little, as long as there is one. The measurements are on [Model performance](model_performance.md#JuliaSNN:-which-protocol-for-which-model).

A plain number keeps `:in_step`, because it works for every model. Ask for `:block` with the keyword `exchange`:

```julia
SNN.sim!(model, 1s; parallel = 4)                          # :in_step
SNN.sim!(network(), 1s; parallel = 4, exchange = :block)   # :block, on a new model
```

## Random input

With random input to every neuron (`PoissonStimulus`, `CurrentNoise`, `BalancedStimulus`), the keyword `streams` decides who draws the random numbers:

| `streams` | Draws | Results |
|:---|:---|:---|
| `:replay` (default) | every partition draws the numbers of the whole network | the spikes of the serial run |
| `:independent` | every partition draws only for its own neurons | other spikes, the same statistics; reproducible for a seed and a number of partitions |

With `:replay` the drawing is not divided and limits the gain. `advise` reports it when `:independent` is faster.

## Read the advice

`advise` runs copies of the model serially and with 2, 4, 8, ... partitions. Your model and the random stream do not change. This is a part of the report
for the network above, with `julia -t 8`:

```text
Wall time of one simulated second
  serial                                                626.0 ms
  2 partitions                                          532.0 ms
  4 partitions                                          402.0 ms
  8 partitions                                          326.0 ms
  12 partitions                                         391.0 ms  predicted
  2 partitions, streams = :independent                  424.0 ms
  4 partitions, streams = :independent                  268.0 ms
  8 partitions, streams = :independent                  142.0 ms

Partitions
  exchange = :block, every 8 step(s): the smallest delay

With the present threads: sim!(model, duration; parallel = 8, exchange = :block)
```

- **Times.** Lower is faster. `predicted` marks numbers of threads that Julia does not have now: start Julia with that number and ask again.
- **Protocol.** The report gives the protocol, and says why `:block` is not possible.
- **Random input.** Here it limits the partitions: 8 of them take 326 ms with the random numbers of the serial run and 142 ms with their own. To use
  them, call `advise(model; streams = :independent)`.
- **Chosen number.** The smallest number of threads that is at most 10 % slower than the fastest.

Ask on the machine of the real simulation, with nothing else running. A network that has not run yet is measured in its first
moments: if its activity changes much later, run it for a while and ask again. For a plastic network give `plastic = true`.

## Several runs of one model

`sim!(model, ...; parallel = n)` divides the model and joins it again at every call. Keep the partitions for a simulation in many pieces. With
`:block` this is necessary: a model that has run has spikes in flight, and can be divided again only with `:in_step`. (`parallel = advice` and `:auto` then
use `:in_step`; `parallel = 4, exchange = :block` gives a warning and runs serially.)

```julia
using Random
Random.seed!(1)                                 # before `partition`, which takes the random stream
model = network()
pm = SNN.SNNModels.partition(model, 4; dt = 0.125ms, exchange = :block)
for _ in 1:10
    SNN.sim!(pm, 100ms)
end
SNN.gather!(pm)                                 # the state is back in `model`
```

Until `gather!`, the original model cannot be simulated or saved. With `:block` the duration of every run must be a multiple of the
exchange period.

## Several machines

With MPI every process runs some of the partitions on its threads. Use `:block`, so that the processes exchange one message per block. Only the first process builds and holds the model:

<!-- norun -->
```julia
using SNNModels, MPI                            # mpirun -n 2 julia -t 40 script.jl
transport = mpi_transport()
model = MPI.Comm_rank(MPI.COMM_WORLD) == 0 ? build_model() : nothing    # `build_model`: a function of yours
pm = SNNModels.partition(model, 80; dt = 0.125ms, exchange = :block, streams = :independent, transport)
sim!(pm, 10s)
gather!(pm)                                     # the model of the first process has the state and the records
```

- **Use one process per machine**, with a thread per core. One process per core is slower and needs far more memory.
- **A second machine pays only for large networks**, see [Several machines](model_performance.md#Several-machines).
- Turnover, connections of rate units and `perturbation!` are not supported with several processes.

## Perturbations

A `perturbation!` runs in every partition, with the neurons of that partition. Declare with `LocalPerturbation` that it treats each neuron by
itself. It needs `:in_step`:

```julia
hyperpolarise = SNN.LocalPerturbation((; P, t, _...) -> (100 <= t < 200 && (P[1].v .-= 0.1f0)))
SNN.sim!(model, 300ms; parallel = 4, perturbation! = hyperpolarise)
```

`perturbation_tests` runs several named perturbations of one model, one after the other or at the same time.

## Your own populations and rules

The meaning of the fields of a new population is found by building it with other numbers of neurons. If a field can be read in two ways, an
`ArgumentError` names it: declare it with [`partition_layout`](@ref), whose docstring also lists what cannot be detected.

## Limits

- Partitions need Julia 1.13.4 and SNNModels 2.8.
- Not supported: `HetRec` and the FORCE connections.
- Equality with the serial run needs at least 32 neurons per partition in every population; otherwise a warning says that rounding may differ.
- Give the simulation its own cores: the partitions wait for the slowest one.
- When more tasks wait than Julia has threads, a partition can take one of them, and the run waits until this task ends.
- `Ctrl-C` stops a run of the main task. Stop a run in a task of its own with `schedule(task, InterruptException(); error = true)`.
- The keyword `neurons_per_thread` and `set_optimal_neurons_per_thread!` are an older way to use threads. They are obsolete: use `parallel`.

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
