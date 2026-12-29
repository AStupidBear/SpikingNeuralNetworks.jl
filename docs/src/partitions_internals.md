# Internals of the partitions

```@meta
CurrentModule = SNNModels
```

Functions and types that the partitioned runs and the arrival of delayed spikes use internally. They can change without notice. The pages for users are
[Parallelization](parallelization.md) and [Plasticity rules](catalogue/plasticity_rules.md).

## Partitions

```@autodocs
Modules = [SNNModels]
Public  = false
Filter  = t -> !(t in (SNNModels.ConditionError, SNNModels.FieldRole, SNNModels.SendsSpikes, SNNModels.NoDraws))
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

## Delayed spikes

```@autodocs
Modules = [SNNModels]
Filter  = t -> !(t in (SNNModels.sees_arrivals, SNNModels.arriving_spikes, SNNModels.arriving_flags, SNNModels.seen_trace, SNNModels.expect_weight_changes!))
Pages   = ["connections/arrival/arrival_events.jl", "connections/arrival/arrival_queues.jl", "connections/arrival/arrival_rules.jl",
           "connections/arrival/presynaptic_traces.jl", "connections/arrival/spike_ring.jl", "utils/prefetch.jl"]
```
