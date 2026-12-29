# Model performance

How long one simulated second takes, for which model, with which protocol, and compared with
[Auryn](https://fzenke.net/auryn/), [NEST](https://www.nest-simulator.org/) and [Brian2](https://briansimulator.org/). How partitions,
`:in_step` and `:block` work is explained on [Parallelization](parallelization.md).

All times are **milliseconds of wall time per simulated second** (ms/s), unless stated: 1000 is real time, lower is faster.

- **JuliaSNN alone:** 16 threads are 6 to 10 times faster than one, for networks of 10 000 neurons and more without turnover. `:block` is the faster protocol, or as fast as `:in_step`, wherever the
  model allows it.
- **Large plastic networks on 32 cores:** JuliaSNN and Auryn are equally fast with STDP. With short-term plasticity JuliaSNN needs 0.75 times the time of
  Auryn at 100 000 neurons. NEST needs 5 to 12 times the time of JuliaSNN, and Brian2 17 to 32 times.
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

An earlier comparison on one core, with other networks. It compares SNNModels 2.0 (v2) with its predecessor 1.9.1 (v1), Auryn and Brian2.

- **Machine.** Intel Xeon w5-3425, Linux 6.8, Julia 1.12.6, Brian2 2.9.0 (`cpp_standalone`,
  g++ 13.3 with Brian2's default flags), Auryn 0.8.3 (`-O3 -march=native -ffast-math`). One thread, pinned to an idle core.
- **Precision.** Julia and Auryn use `Float32`, Brian2 uses `float64`. Julia `Float64` runs are
  reported where relevant.
- **Timing.** Median of 3 processes. Only the simulation is timed: compilation and network construction are excluded.
- **Correctness.** Timings are only compared between runs that agree:
  - single LIF neuron: identical spike times across the three simulators;
  - STDP final weights: equal to within 1e-6 between v1, v2 and Brian2;
  - balanced network: matching rate and CV-ISI distributions at N = 4000.
- **Data.** `validation/profilation_v1.10/perf/final_v2` in the `JuliaSNN_publication` repository.

### Balanced E/I network

A network of leaky integrate-and-fire neurons:

- 80 % excitatory neurons, K = 100 inputs per neuron;
- current-based synapses with a 5 ms time constant;
- 0.8 ms delays, dt = 0.1 ms, recording off.

The table gives the wall-clock time per simulated second.

| N | v1 (s) | v2 (s) | Auryn (s) | Brian2 (s) | v2 ns per neuron-step |
|:---|---:|---:|---:|---:|---:|
| 500 | 0.0614 | 0.00697 | 0.00728 | 0.00916 | 1.40 |
| 1 000 | 0.132 | 0.0121 | 0.0149 | 0.0157 | 1.21 |
| 2 000 | 0.283 | 0.0218 | 0.0301 | 0.0351 | 1.09 |
| 4 000 | 0.606 | 0.0437 | 0.0618 | 0.0590 | 1.09 |
| 10 000 | 1.79 | 0.109 | 0.166 | 0.169 | 1.09 |
| 20 000 | - | 0.235 | 0.359 | 0.313 | 1.17 |
| 50 000 | - | 0.684 | 1.05 | 0.961 | 1.37 |

- **v2 against v1:** v2 is 9 to 16 times faster than v1. v1 was measured only up to N = 10 000.
- **v2 against Auryn and Brian2:** v2 is 1.0 to 1.6 times faster than Auryn and Brian2 at every size.
- **Spike recording:** recording every spike costs v2 6 % at N = 5 000 and 1 % at N = 50 000.
- **Memory:** the synapse arrays take 8.3 bytes per synapse, close to Auryn's 8.5. Brian2 takes 42.
  - Julia's peak RSS has a fixed part of about 800 MB for the runtime, the package code and the JIT.
  - Auryn and Brian2 use 26 to 212 MB in total.

![Balanced E/I network](assets/performance/F1_scaling_balanced.png)

### Neuron models

The table gives the cost of integrating each neuron model, in ns per neuron per step. The setup is
N = 10 000 neurons with no synapses, driven into the spiking regime.

| model | v1 | v2 Float32 | v2 Float64 | Brian2 | Auryn |
|:---|---:|---:|---:|---:|---:|
| IF | 5.48 | 1.28 | 3.00 | 2.72 | 3.14 |
| AdEx | 10.1 | 3.05 | 5.19 | 11.3 | 6.83 |
| HH | 36.0 | 7.97 | 11.0 | 27.8 | - |
| Izhikevich | 0.96 | 0.65 | 1.30 | 1.06 | 2.84 |
| Morris-Lecar | 33.6 | 7.73 | 33.2 | 30.2 | - |
| Tripod | 53.4 | 11.4 | 32.7 | - | - |
| BallAndStick | 34.6 | 7.07 | 18.4 | - | - |

A dash means the model is not available in that simulator. The integration schemes of the
simulators differ, so the firing rates are similar but not identical: AdEx fires at 71 Hz in Julia
and at 81 Hz in Brian2 and Auryn.

![Neuron models](assets/performance/F2_neuron_models.png)

### Synaptic plasticity

#### STDP rules

The test is 200 or 10 000 Poisson inputs onto one neuron, with 20 s simulated. The table gives the
wall-clock time in seconds.

| synapses | rule | v1 | v2 | Auryn | Brian2 |
|:---|---:|---:|---:|---:|---:|
| 200 | pair | 0.0965 | 0.0186 | 0.0238 | 0.0430 |
| 200 | triplet | 0.103 | 0.0188 | 0.0247 | 0.0443 |
| 10 000 | pair | 0.314 | 0.0239 | 0.0464 | 0.0579 |
| 10 000 | triplet | 0.390 | 0.0260 | 0.0477 | 0.0810 |
| 10 000 | weight-dependent | 0.411 | 0.0477 | 0.0703 | 0.0581 |

STDP is event-driven in v2, as it is in Auryn and Brian2. Its cost therefore grows slowly with the
number of synapses.

#### Voltage-based STDP (Clopath)

This uses the same setup as the STDP rules, with 20 s simulated. Auryn has no voltage-based STDP
rule. The Brian2 event-driven version is hand-written for this comparison.

| synapses | v1 dense | v2 dense | v2 event-driven | Brian2 dense | Brian2 event-driven |
|:---|---:|---:|---:|---:|---:|
| 200 | 0.295 | 0.0543 | 0.0270 | 0.0892 | 0.0476 |
| 10 000 | 2.32 | 1.91 | 0.0377 | 2.57 | 0.0557 |

- **Dense mode** (`vSTDPDenseParameter`) updates every synapse at every step, so its cost grows with
  the number of synapses.
- **Event-driven mode** (`vSTDPParameter`, the default in v2) brings the cost at 10 000 synapses
  down to about 1.6 times that of pair STDP, against about 80 times for dense mode.

#### Plastic network

This is the balanced network with pair STDP on the E→E connections. The table gives the time per
simulated second for N = 10 000.

| | v1 | v2 | Auryn | Brian2 |
|:---|---:|---:|---:|---:|
| static | 1.81 | 0.111 | 0.166 | 0.170 |
| plastic E→E | 2.11 | 0.167 | 0.223 | 0.380 |

All four simulators give the same rates (6.7 to 6.9 Hz) and the same final E→E weight
distributions.

![Plasticity](assets/performance/F3_plasticity.png)

### Delays and Poisson input

Both tests use the balanced network with N = 10 000. The tables give the time per simulated second.

**Synaptic delays.** In v2 the delays are stored in ring buffers, so the cost does not depend on
the delay length.

| delay | v1 | v2 | Auryn | Brian2 |
|:---|---:|---:|---:|---:|
| 1 ms | 1.92 | 0.108 | 0.167 | 0.169 |
| 10 ms | 2.17 | 0.110 | 0.169 | 0.170 |

**Poisson input.** The network receives input from a Poisson population, and the table gives the
rate of each input neuron.

| input rate | v1 | v2 | Auryn | Brian2 |
|:---|---:|---:|---:|---:|
| 1 Hz | 2.79 | 0.124 | 0.183 | 0.500 |
| 50 Hz | 6.59 | 0.208 | 0.307 | 0.612 |
| 500 Hz | 49.3 | 0.904 | 1.25 | 1.57 |

![Delays and Poisson input](assets/performance/F4_delay_poisson.png)

### Notes

- **Precision:** `Float64` populations cost 1.4 to 4 times the `Float32` ones, depending on the
  model, and 2.3 times on the E/I network.
- **Single-step calls** (very small networks stepped one `train!` call at a time, as in the plasticity tests above; SNNModels 2.0.1):
  - Pair STDP at 10 000 synapses takes 0.020 s.
  - Event-driven voltage-based STDP at 10 000 synapses takes 0.036 s.
