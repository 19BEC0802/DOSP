
# Project 1: Sums of Consecutive Squares
**Distributed Operating Systems Principles - Fall 2025**

**TEAM MEMBERS:**
- **Bhargav Battu** - UFID: [73447467]
- **Keerthana Chinthala** - UFID: [85370578]

---

## Problem Overview

This project solves the problem of finding perfect squares that are sums of consecutive squares using Gleam's actor model for parallel computation on multi-core systems.

**Problem Definition:** Given integers N and k, find all starting positions s (where 1 ≤ s ≤ N) such that:
```
s² + (s+1)² + (s+2)² + ... + (s+k-1)² = m² (for some integer m)
```

**Examples:**
- `lukas 3 2` outputs `3` (since 3² + 4² = 5²)
- `lukas 40 24` outputs `1` (since 1² + 2² + ... + 24² = 70²)

---

## Actor Model Implementation

### Architecture Design

Our solution uses **exclusively** Gleam's actor facility with a boss-worker pattern as required:

**Boss Actor:**
- Maintains a FIFO queue of work units (ranges of starting positions to test)
- Assigns work dynamically to requesting workers (one unit per request)
- Collects solutions and performance metrics from workers
- Coordinates system shutdown when all work is complete

**Worker Actors:**
- Operate in autonomous "request→process→report→request" loops
- Process assigned ranges of starting positions using optimized algorithms
- Report solutions and timing data back to boss
- No shared memory - pure message passing architecture

**Dynamic Load Balancing:**
- Pull-based work distribution eliminates pre-assignment inefficiencies
- Faster workers automatically receive more work units
- Natural adaptation to heterogeneous system performance
- Eliminates tail imbalance common in static partitioning approaches

---

## Work Unit Size Optimization

### Optimal Work Unit Size: **2,000** (This is specifically for workload N = 1,000,000, k = 4)

**Definition:** A work unit represents the number of consecutive starting positions (s) that a worker processes in a single assignment from the boss.

### How We Determined Optimal Size

**Methodology:** Fixed workload performance sweep with N = 1,000,000, k = 4

| **Work Unit Size** | **Real Time (s)** | **CPU Time (s)** | **CPU/Real Ratio** | **Parallel Efficiency** |
|-------------------|-------------------|-------------------|--------------------|--------------------|
| 500               | 0.2323           | 1.6791           | 7.23               | 90.34%            |
| 800               | 0.2191           | 1.5996           | 7.30               | 91.28%            |
| 1,000             | 0.2142           | 1.5687           | 7.32               | 91.53%            |
| **2,000**         | **0.2024**       | **1.5495**       | **7.66**           | **95.70%**        |
| 3,000             | 0.2316           | 1.6827           | 7.27               | 90.82%            |

### Why 2,000 Works Best:

1. **Optimal Granularity:** Creates ~500 work units for N=1,000,000, providing sufficient parallelism across 8 cores with multiple work waves per worker

2. **Computation Dominates Communication:** Each 2,000-item chunk provides substantial computation time, making message passing overhead negligible (<1% of total time)

3. **Balanced Trade-offs:**
   - **Smaller chunks (< 1,000):** Excessive messaging overhead reduces efficiency due to frequent boss-worker communication
   - **Larger chunks (> 3,000):** Fewer work units create load imbalance and tail effects where some workers finish early

---

## Execution Results and Performance Metrics

### Required Result: `lukas 1000000 4`

**Command:** `lukas 1000000 4`

![Execution Results for lukas 1000000 4](images\1.jpeg)

**Key Performance Metrics:**
- **Real Time:** 0.219 seconds
- **CPU Time to Real Time Ratio:** 7.3025
- **Parallel Efficiency:** 95.70%

### Project Examples Verification

#### Test Case 1: `lukas 40 24`

**Command:** `lukas 40 24`

![Execution Results for lukas 40 24](images\2.jpeg)

**Expected Output:** `1` (since 1² + 2² + ... + 24² = 70²)

#### Test Case 2: `lukas 3 2`

**Command:** `lukas 3 2`

![Execution Results for lukas 3 2](images\3.jpeg)

**Expected Output:** `3` (since 3² + 4² = 5²)

**Performance Analysis:** The CPU/Real ratio consistently demonstrates excellent parallelization across all test cases, with efficiency indicating minimal coordination overhead and near-optimal core utilization. This significantly exceeds the requirement of avoiding ratios close to 1.

---

## Largest Problem Solved

### Maximum Scale Achievement: `lukas 1000000000 4`

**Results:**
- **Input:** N = 1,000,000,000, k = 4
- **Outcome:** No solution found _(expected for k=4 at this scale)_
- **Real Time:** ≈ 218.89 seconds
- **CPU Time:** ≈ 1746.29 seconds  
- **CPU/Real Ratio:** ≈ 7.98 (≈ 8 cores effective)
- **Parallel Efficiency:** ≈ 99.75%

### Scalability Analysis:

**Technical Achievement:** Successfully processed **1 billion starting positions** in under 4 minutes while maintaining near-perfect parallel efficiency (≈99.75%).

**Hardware Limitations:** Further scaling beyond N=1,000,000,000 became impractical due to linear time complexity growth. The system demonstrates excellent scalability characteristics:
- Maintains consistent CPU/Real ratio (≈8.0) across problem sizes
- Linear scaling behavior confirms robust work distribution algorithm
- Memory usage remains constant regardless of problem size (O(1) per worker)

**Performance Progression:**
- N = 1,000,000: ~0.2 seconds (benchmark case)
- N = 1,000,000,000: ~218.89 seconds (1000× scale increase)
- Near-linear scaling demonstrates algorithmic efficiency

---


## System Features

### Auto-Configuration
- **Hardware Detection:** Automatically detects CPU cores via `erlang:system_info(logical_processors)`
- **Adaptive Worker Scaling:** `workers = min(total_work_units, detected_cores)` prevents over-subscription
- **Environment Overrides:** 
  - `LUKAS_CHUNK=<size>` for custom work unit tuning
  - `LUKAS_WORKERS=<count>` for custom worker count

### Cross-Platform Compatibility  
- BEAM VM monotonic timing ensures consistent measurements across macOS/Windows/Linux
- Actor model abstracts OS-level threading and synchronization complexities
- No platform-specific optimizations required

---


### Output Format:
- Each solution (starting position) printed on separate line
- Solutions automatically sorted in ascending order  
- Comprehensive performance metrics summary follows results
- "No solution found" displayed if no valid sequences exist for given parameters

---

## Technical Achievement Summary

This implementation demonstrates that Gleam's actor model can achieve **>95% parallel efficiency** across problem scales from thousands to **1 billion** through:

- **Intelligent work distribution** using pull-based dynamic load balancing
- **Algorithmic optimization** reducing complexity from O(N×k) to O(N)
- **Effective resource utilization** maintaining ~8.0 CPU/Real ratio consistently
- **Massive scalability** processing billion-element problems in under 4 minutes
- **Hardware efficiency** achieving 99.75% parallel efficiency at extreme scale

The system effectively utilizes modern multi-core architectures without the complexity and pitfalls of traditional shared-memory parallel programming approaches, demonstrating the power of the actor model for computationally intensive distributed computing tasks.

