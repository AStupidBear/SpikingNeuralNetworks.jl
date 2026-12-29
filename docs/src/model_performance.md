# Model performance

How long one simulated second takes, for which model, with which protocol, and compared with
[Auryn](https://fzenke.net/auryn/), [NEST](https://www.nest-simulator.org/) and [Brian2](https://briansimulator.org/). How partitions,
`:in_step` and `:block` work is explained on [Parallelization](parallelization.md).

All times are **milliseconds of wall time per simulated second** (ms/s), unless stated: 1000 is real time, lower is faster.

- **JuliaSNN alone:** 16 threads are 6 to 10 times faster than one, for networks of 10 000 neurons and more without turnover. `:block` is the faster protocol, or as fast as `:in_step`, wherever the
  model allows it.
- **Large plastic networks on 32 cores:** JuliaSNN and Auryn are equally fast with STDP. With short-term plasticity JuliaSNN needs 0.75 times the time of
  Auryn at 100 000 neurons. NEST needs 5 to 12 times the time of JuliaSNN, and Brian2 17 to 32 times.
- **One core:** JuliaSNN needs 0.62 to 0.73 times the time of Auryn for a balanced network of 1000 to 10 000 neurons. For neurons with dendrites it is 3.0 to 3.5 times faster than Brian2 with its default scheme.
  With plastic synapses onto a single neuron, Brian2 is as fast as JuliaSNN or up to twice as fast in most tests.
- **Small networks on 32 cores:** Auryn is faster with STDP. At 10 000 neurons JuliaSNN takes 13 % longer.

These are single types of network on one type of machine. Measure your own model with [`advise`](parallelization.md#Read-the-advice).

## JuliaSNN: which protocol for which model

Speed relative to one thread, in brackets the time in ms/s. **Bold** is the protocol to use; both are bold if they are within 5 %.

| Model | Neurons | One thread | `:in_step`, 8 | `:block`, 8 | `:in_step`, 16 | `:block`, 16 |
|:---|---:|---:|---:|---:|---:|---:|
| `IF` | 1000 | 28 | 1.0 (27) | **1.4 (20)** | 0.7 (40) | **1.2 (23)** |
| `IF` | 10 000 | 255 | 4.3 (59) | **4.9 (52)** | 4.5 (57) | **6.1 (42)** |
| `IF` | 200 000 | 5717 | **6.0 (957)** | **6.0 (950)** | 8.9 (644) | **9.5 (603)** |
| `IF` | 1 000 000 | 31 540 | **5.6 (5675)** | **5.6 (5660)** | 6.7 (4712) | **7.8 (4038)** |
| `AdEx` | 50 000 | 3748 | **6.1 (618)** | **6.1 (617)** | **9.8 (382)** | **10.3 (365)** |
| `AdEx` | 1 000 000 | 81 010 | **5.8 (13 910)** | **5.9 (13 670)** | 8.3 (9765) | **8.8 (9200)** |
| `AdEx` with STDP | 10 000 | 837 | 5.0 (167) | **5.6 (150)** | 6.9 (121) | **8.2 (102)** |
| `AdEx` with STDP | 50 000 | 4270 | 5.1 (832) | **5.4 (785)** | 7.8 (549) | **8.8 (487)** |
| `AdEx` with STDP, 1000 inputs | 100 000 | 39 790 | 5.2 (7588) | **6.1 (6498)** | 6.7 (5975) | **8.0 (4948)** |
| `AdEx` with STDP and normalization | 50 000 | 4728 | 5.4 (878) | **5.7 (826)** | 8.1 (582) | **9.1 (517)** |
| `Tripod`, no delay | 4000 | 1137 | **5.8 (197)** | no | **7.7 (147)** | no |
| `Tripod`, no delay | 16 000 | 4895 | **6.4 (760)** | no | **10.6 (463)** | no |
| `AdEx` with turnover | 4000 | 375 | **2.3 (164)** | no | **2.2 (171)** | no |
| `AdEx` with turnover | 50 000 | 14 190 | 1.1 (13 040) | no | 1.0 (14 000) | no |

![Speed relative to one thread by number of threads](assets/performance/run_modes.png)

*Speed relative to the serial run. LIF is the `IF` population, K the number of inputs per neuron. `:block` does not exist for the Tripod network, which has no delay, and for turnover.*

### Why, model by model

![Share of the parts of a step in the run time on 16 threads](assets/performance/phases.png)

*Where the time goes on 16 threads. The number at the end of a bar is the time in ms/s.*

- **`IF`, fixed weights.** The lightest neuron. A small network has little work to divide: at 1000 neurons the exchange and the waiting take more than
  half of the time of `:in_step` on 16 threads, which is slower than one thread. Use `:block` on 4 threads there. From 200 000 neurons on, 8 threads
  give the same speed with both protocols.
- **`AdEx`, fixed weights.** More work per neuron, so the threads wait for a smaller part of the time. Both protocols are close; the gain is
  the largest of all networks with delays, 10 times on 16 threads.
- **`AdEx` with STDP.** The synapses take a large part of the time, and their work changes from step to step. `:in_step` waits for the slowest partition in every step;
  `:block` averages over 8 steps. With 1000 inputs per neuron the waiting falls from 1290 to 450 ms/s on 16 threads.
- **`AdEx` with STDP and normalization.** As STDP. The normalization is divided as well, because all the synapses of a neuron are in one
  partition.
- **`Tripod`, no delay.** The heaviest neuron: its update is 90 % of the serial run and is divided almost perfectly. `:block` is not possible without
  delay, and little would be gained by it.
- **`AdEx` with turnover.** The rewiring of the synapses runs on one thread. At 4000 neurons partitions give a factor of 2. At 50 000 neurons the rewiring
  is more than 90 % of the time with partitions, and they gain 15 % at most: more threads hardly pay.

### By size and by delay

![Time of :in_step over the time of :block by network size and by delay](assets/performance/block_over_in_step.png)

*Above 1, `:block` is faster. Left: `IF`, 100 inputs per neuron. Right: `AdEx`, fixed weights, 16 threads.*

- **Size.** The work between two meetings grows with the network, so the lead of `:block` falls from 1.7 at 1000 neurons to 1.07 at 200 000 (16 threads).
  The rise at 1 000 000 comes with large differences between the nodes.
- **Delay.** Any delay helps, also one of a single step. Beyond two steps a longer delay adds little.
- **Threads.** More threads mean less work for each and more waiting: the lead of `:block` grows with the number of threads.

### Networks and conditions

- 80 % excitatory and 20 % inhibitory neurons, random connections, 100 inputs per neuron unless stated; the inputs of the Tripod network grow with its size.
- `dt = 0.1ms`, delay 0.8 ms (Tripod: none), so `:block` exchanges once per 8 steps. Nothing is recorded.
- One cluster node used alone, 2 x 20 cores Intel Xeon E5-2698 v4, Julia 1.13.5. Median of runs of 1 s in 2 to 5 launches. At 1 000 000 neurons the times depend on
  the node, by up to a factor of 1.9.

## Other simulators: one machine, many cores

Two networks of leaky integrate-and-fire neurons with 1000 inputs per neuron, `dt = 0.125ms` and a delay of 1 ms: one with pair STDP on the connections between excitatory
neurons, one with short-term plasticity. All simulators run the same network with the same parameters.

Best time with at most 32 cores, in brackets the number of cores:

| | STDP, 10 000 neurons | STDP, 100 000 | Short-term, 10 000 | Short-term, 100 000 |
|:---|---:|---:|---:|---:|
| JuliaSNN `:block` | 124 (32) | **1616** (32) | **56** (32) | **390** (32) |
| JuliaSNN `:in_step` | 212 (32) | 2153 (32) | 86 (32) | 460 (32) |
| JuliaSNN, one thread | 1274 (1) | 20 880 (1) | 556 (1) | 6033 (1) |
| Auryn | **110** (32) | **1607** (32) | **54** (32) | 520 (32) |
| NEST | 371 (32) | 8448 (32) | 216 (32) | 4647 (32) |
| Brian2 | 3767 (16) | 26 800 (16) | 1730 (4) | 12 350 (16) |

![Time by number of cores, 100 000 neurons](assets/performance/simulators_cores.png)

![Best time by network size](assets/performance/simulators_size.png)

- **Auryn.** With STDP it is faster in small networks, and level with JuliaSNN from 56 000 neurons on. With short-term plasticity the two are level up to 18 000 neurons, and JuliaSNN is faster
  in larger networks, on one core as well (6033 against 9436 ms/s at 100 000 neurons).
- **NEST.** It uses all 32 cores well, but starts from a longer time on one core: it executes more instructions, in double precision.
- **Brian2.** Its generated code runs a synaptic pathway on one thread if the pathway writes to a neuron. The table shows the faster of two forms of the
  model, with the plasticity in the pathway of the input or in one of its own.
- **Memory** at 100 000 neurons with STDP on the cores of the table: Auryn 2.1 GB, NEST 5.7, JuliaSNN 5.9, Brian2 8.7.

**Do the simulators agree?** Five seeds of the networks with 10 000 neurons give:

| | STDP: rate of E (Hz) | STDP: mean weight / maximum | STDP: SD of the weights / maximum | Short-term: rate of E (Hz) |
|:---|---:|---:|---:|---:|
| JuliaSNN | 6.55 | 0.4995 | 0.00564 | 2.27 |
| Auryn | 6.57 | 0.4995 | 0.00565 | 2.26 |
| Brian2 | 6.55 | 0.4996 | 0.00566 | 2.27 |
| NEST | 6.51 | 0.4992 | 0.00577 | 2.27 |

The weights of NEST spread slightly more than the others. These NEST runs place the delay on the axon with relay neurons; the timed ones do without, and their
rates agree with JuliaSNN.

### Voltage-dependent STDP

Exponential neurons with the voltage rule (`vSTDPParameter`), best time in ms/s with at most 32 cores:

| | 10 000 neurons | 100 000 neurons |
|:---|---:|---:|
| JuliaSNN `:block` | 107 | 1023 |
| JuliaSNN, one thread | 1276 | 16 240 |
| NEST | 10 402 | 167 353 |
| Brian2 | 14 665 | 264 754 |

**Do not read this table as a ranking of the simulators**, because they do not do the same work. JuliaSNN collects the potentiation of a synapse and applies it when a presynaptic spike
arrives; the Brian2 model updates every synapse in every step. NEST needs relay neurons for the axonal delay and solves the neuron with an adaptive
method, and its rate is 6 % lower. The agreement of Brian2 with the others was not tested for this network. Auryn was not run with this rule.

### Conditions

- The same cluster nodes as above. One second of warm-up, then the median of three simulated seconds, then the median of three seeds (Brian2: one run of 3 s per
  seed; voltage rule at 100 000 neurons: two seeds). Build and compile times are not included.
- JuliaSNN: development version of SNNModels 2.8.0, Julia 1.13.5, `streams = :independent`, single precision. In 24 configurations the release candidate took 0.94 to 1.02 times as long.
- Auryn 0.8.4 with MPI, single precision. NEST 3.10.0, the faster of threads and MPI, double precision. Brian2 2.11.0, C++ standalone with OpenMP, double precision.
- Data and scripts: `validation/partition_performance` in the `JuliaSNN_publication` repository.

## Several machines

`AdEx` neurons with STDP, `:block`, `dt = 0.1ms`, delay 0.8 ms, on one and two nodes of 40 cores with 40 Gb/s Ethernet:

![Time on one and two nodes by layout](assets/performance/nodes.png)

| Neurons, inputs per neuron | One node, 40 threads | Two nodes, 40 threads each | Two nodes, 40 processes each |
|:---|---:|---:|---:|
| 10 000, 100 | **68** | 137 | 196 |
| 20 000, 1000 | 408 | **293** | 409 |
| 100 000, 1000 | 2602 | **1799** | 2445 |

A second machine pays when it saves more work than the exchange between the machines costs. Use one process per machine: with one process per core the exchange takes
longer, and 80 processes need 88 GB instead of 10 at 100 000 neurons. More than two machines were not measured.

## Other simulators: one core

SNNModels 2.8.0 (Julia 1.13.5), Auryn 0.8.4 and Brian2 2.11.0 (C++ standalone), each on one thread of the same core of an Intel Xeon w5-3425, `dt = 0.1ms`, nothing recorded. Median of
three runs, without build and compile time. JuliaSNN and Auryn use single precision, Brian2 double.

![Time by number of neurons on one core](assets/performance/one_core.png)

### Balanced network

Leaky integrate-and-fire neurons, 80 % excitatory, 100 inputs per neuron, current synapses of 5 ms, delay 0.8 ms. Times in ms/s:

| Neurons | JuliaSNN | Auryn | Brian2 |
|:---|---:|---:|---:|
| 500 | 6.7 | 7.4 | **6.5** |
| 1000 | **10.9** | 14.9 | 12.7 |
| 2000 | **19.9** | 29.7 | 27.7 |
| 4000 | **39.7** | 60.4 | 54.1 |
| 6000 | **62.9** | 91.9 | 83.7 |
| 8000 | **79.8** | 124.3 | 111.2 |
| 10 000 | **98.6** | 157.8 | 137.2 |

From 1000 neurons on, JuliaSNN needs 0.62 to 0.73 times the time of Auryn and 0.72 to 0.86 times that of Brian2. The firing rates of JuliaSNN are within 3 % of the other two
at every size (6.7 Hz at 10 000 neurons).

### Tripod network

Neurons with a soma and two dendrites (`Tripod`), AMPA, NMDA and GABA receptors, 100 inputs per neuron, delay 1 ms. Auryn has no neurons with dendrites. In Brian2 the neuron is built with
[Dendrify](https://dendrify.readthedocs.io) 2.2.0, in two versions with the same physical parameters:

- **default scheme:** what Brian2 and Dendrify do if nothing else is asked for. Forward Euler for the membrane and the receptors, and Brian2's own threshold, refractory period and reset;
- **scheme of JuliaSNN:** the same steps as in JuliaSNN. Heun method for the membrane, exact receptor update, the same exponential and the same order at a spike.

| Neurons | JuliaSNN | Brian2, default | Brian2, scheme of JuliaSNN |
|:---|---:|---:|---:|
| 250 | **32** | 83 | 111 |
| 500 | **56** | 171 | 220 |
| 1000 | **101** | 339 | 445 |
| 2000 | **195** | 685 | 899 |
| 5000 | **525** | 1744 | 2270 |
| 10 000 | **1180** | 3561 | 4679 |

From 1000 neurons on, JuliaSNN is 3.0 to 3.5 times faster than Brian2 with its default scheme, although it does more work per step, and 4.0 to 4.6 times faster than Brian2 with the same scheme.

**How much the default scheme changes the result.** One neuron with the same input for 2 s:

| Brian2 against JuliaSNN | Default scheme | Scheme of JuliaSNN |
|:---|---:|---:|
| Spikes | 14 and 14 | 14 and 14 |
| Shift of the spikes, median (largest) | 0.8 ms (3.7 ms) later | none |
| Largest difference without spikes: soma | 0.31 mV | 0.0002 mV |
| Largest difference without spikes: dendrites | 2.1 and 3.4 mV | 0.0002 mV |

Two things cause the difference, found by changing one part of the scheme at a time:

1. **The Euler steps of Brian2.** They give most of the difference in the dendrites. The AMPA conductance rises in 0.26 ms, less than three time steps, too fast for Euler to follow exactly.
   This error halves when the time step is halved.
2. **The exponential of JuliaSNN.** JuliaSNN computes `exp(x)` as `(1 + x/256)^256`, which is faster and slightly too small. It accounts for 0.17 mV at the soma and for 0.3 ms of
   the shift of the first spike, and does not shrink with the time step. In this point the default scheme of Brian2 is the more exact one.

In a network the shifts average out: from 250 to 10 000 neurons the mean rates of JuliaSNN and of both versions of Brian2 are within 1 % of each other (17.3 Hz at 10 000 neurons).

Data and scripts of both networks: `validation/scaling_balanced` and `validation/dendritic_scaling` in the `JuliaSNN_publication` repository.

### Neuron models

Cost of one neuron for one time step, in **nanoseconds**. 10 000 neurons without synapses, with a constant input. The step is 0.1 ms, `HH` 0.02 ms and `MorrisLecar` 0.05 ms:

| Model | JuliaSNN | JuliaSNN, `Float64` | Brian2 | Auryn |
|:---|---:|---:|---:|---:|
| `IF` | **1.16** | 2.80 | 2.80 | 2.72 |
| `AdEx` | **3.05** | 5.10 | 9.88 | not comparable |
| `HH` | **7.28** | 10.5 | 25.0 | - |
| `IZ` | **0.62** | 1.21 | 0.88 | not comparable |
| `MorrisLecar` | **7.12** | 31.7 | 32.1 | - |
| `BallAndStick` | 6.63 | 17.9 | - | - |
| `Tripod` | 10.9 | 31.5 | [see above](#Tripod-network) | - |

- **Precision.** Brian2 computes in double precision, so a part of its distance to JuliaSNN is the precision. With `Float64`, JuliaSNN is as fast as Brian2 for `IF` and `MorrisLecar`,
  1.9 to 2.4 times faster for `AdEx` and `HH`, and 1.4 times slower for `IZ` (Izhikevich).
- **Same activity.** The firing rates of JuliaSNN and Brian2 are within 1.3 % of each other for every model.
- **Auryn.** Its `AdEx` fires at 80.8 Hz with this input, JuliaSNN at 72.7 Hz: JuliaSNN holds the adaptation current during the refractory period, Auryn lets it decay. The Brian2 model is
  written to hold it as well. The Izhikevich neuron of Auryn fires at 66 Hz in place of 40 Hz. A dash means that the model was not measured in that simulator.

### Synaptic plasticity

#### STDP rules

200 or 10 000 Poisson inputs onto one neuron, 20 s simulated. Times in ms/s:

| Synapses | Rule | JuliaSNN | Auryn | Brian2 |
|:---|:---|---:|---:|---:|
| 200 | pair | 0.82 | 0.63 | **0.42** |
| 200 | pair with bounds | 0.77 | 0.64 | **0.42** |
| 200 | triplet | 0.82 | 0.71 | **0.44** |
| 200 | weight-dependent | 0.88 | 0.66 | **0.42** |
| 10 000 | pair | **1.07** | 1.97 | **1.11** |
| 10 000 | pair with bounds | **1.11** | 1.94 | **1.08** |
| 10 000 | triplet | **1.11** | 2.01 | 2.20 |
| 10 000 | weight-dependent | 2.11 | 3.10 | **1.14** |

With 200 synapses JuliaSNN is the slowest of the three. With 10 000 synapses it is level with Brian2 for the pair rules, twice as fast for the triplet rule and
nearly twice as slow for the weight-dependent rule. The final weights of the three simulators are equal to within 3e-6.

#### Voltage-dependent rule

The same inputs, 20 s simulated. Auryn has no such rule. Times in ms/s:

| Synapses | Update | JuliaSNN | Brian2 |
|:---|:---|---:|---:|
| 200 | at spikes | 0.96 | **0.56** |
| 200 | every step | **2.2** | 3.1 |
| 10 000 | at spikes | 1.31 | **0.90** |
| 10 000 | every step | **91** | 134 |

- **At spikes** is `vSTDPParameter`, **every step** is `vSTDPDenseParameter`. Both give the same final weights, to within 3e-6, and at 10 000 synapses the first is 69 times faster.
- Brian2 has no built-in version of the rule that updates at spikes. The one timed here was written for this comparison, and it is faster than JuliaSNN.

#### Plastic network

The balanced network above with 10 000 neurons, with and without pair STDP on the connections between excitatory neurons. Times in ms/s:

| | JuliaSNN | Auryn | Brian2 |
|:---|---:|---:|---:|
| Fixed weights | **97** | 156 | 143 |
| STDP | **129** | 201 | 293 |

In a network JuliaSNN is the fastest: with STDP it needs 0.64 times the time of Auryn and 0.44 times that of Brian2. After 10 s the mean weight is the same in all three (40.1 pA) and the
rates are within 1 % of each other.

### Delays and Poisson input

The balanced network with 10 000 neurons and fixed weights. Times in ms/s:

| | JuliaSNN | Auryn | Brian2 |
|:---|---:|---:|---:|
| Delay 1 ms | **95** | 156 | 142 |
| Delay 10 ms | **97** | 157 | 144 |
| Poisson input, 1 Hz per input neuron | **109** | 167 | 420 |
| Poisson input, 50 Hz | **167** | 287 | 521 |
| Poisson input, 500 Hz | **744** | 1198 | 1439 |

The length of the delay does not change the time. The rates of the three simulators are within 5 % of each other in every row.

### Conditions of the one-core tests

- The machine, the versions and the precision are those given at the top of this section. Brian2 uses the scheme it chooses by itself, except where the table says otherwise.
- **Agreement of a single neuron.** One `IF` neuron with the same input fires 59 spikes in all three simulators. The spike times drift apart by up to 4.3 ms, because the simulators apply inputs,
  decay and refractory period in a different order within a step.
- Data and scripts: `validation/one_core_models` in the `JuliaSNN_publication` repository.
