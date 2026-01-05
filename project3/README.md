# Project 3: Chord P2P System and Simulation
**Distributed Operating Systems Principles - Fall 2025**

**TEAM MEMBERS:**
- **Bhargav Reddy Battu** - UFID: 73447467
- **Keerthana Chinthala** - UFID: 85370578

---

## Problem Overview

This project implements the **Chord Distributed Hash Table (DHT)** protocol using Gleam's actor model to create a scalable peer-to-peer lookup service. The system creates a ring topology where each peer operates as an independent actor, handling distributed key-value operations while maintaining efficient routing through finger table optimization.

The core challenge involves building a distributed system where nodes can join a network, route requests efficiently using O(log N) hops, and maintain data consistency across the peer-to-peer topology. Each peer generates configurable lookup requests while the system measures routing performance to validate the effectiveness of the Chord protocol implementation.

**Key Requirements:**
- **Actor Model**: One actor per peer with exclusive message passing
- **Chord Protocol**: Join operations and successor finding with finger table optimization  
- **Key-Value Store**: String values associated with integer keys
- **Request Generation**: Each peer makes configurable number of requests
- **Performance Measurement**: Average hop count analysis for routing efficiency

---

## What is Working

- **Complete Chord Protocol Implementation**: All core Chord operations including join, routing, and finger table maintenance
- **Actor-Based Architecture**: One actor per peer with exclusive message passing as required
- **Key-Value Operations**: Put/Get operations with string values associated with integer keys
- **Request Generation**: Each peer successfully makes the specified number of requests
- **Hop Count Measurement**: Accurate tracking and reporting of average routing hops
- **Scalable Network Coordination**: Successfully tested up to 10,000 concurrent peer actors
- **Performance Monitoring**: Real-time collection of routing statistics from all peers
- **Simple Object Access Service**: Key-string association service implemented on top of Chord protocol
- **Network Join and Routing**: Full implementation of Chord paper Section 4 specifications
- **Logarithmic Scaling**: Maintains O(log N) performance across network size increases

---

## Implementation Requirements Satisfied

- **Request Timing**: Each peer sends requests at 1 request/second rate as specified
- **Program Termination**: System exits when all peers complete their specified number of requests  
- **No Shared Memory**: Exclusive use of actor framework with message passing only
- **Command Line Format**: Accepts `numNodes numRequests` parameters as required
- **Output Specification**: Prints average number of hops (node connections) to deliver messages
- **Actor Modeling**: One actor per peer - no other forms of parallelism used
- **API Compatibility**: Similar API to Chord paper specifications with message-based operations

---

## Actor Model Implementation

Our Chord implementation uses Gleam's actor model exclusively, creating a distributed peer-to-peer architecture where each node operates independently. Every peer runs as an autonomous actor with its own message loop, maintaining successor references and finger tables for efficient routing. The actors handle FindSuccessor, Put, and Get operations through pure message passing while generating random requests to other nodes in the network.

The main coordinator process orchestrates the overall system lifecycle, setting up the initial Chord ring topology and collecting performance statistics in real-time. This coordinator gathers hop count data from all peer actors, calculates routing efficiency metrics, and manages the startup and shutdown phases. The entire architecture operates without shared memory, relying entirely on asynchronous message passing between actors.

The distributed routing system works by having FindSuccessor messages traverse finger tables for efficient lookup operations. Each actor maintains minimal state consisting of its finger table and local key-value storage, while the system provides real-time hop count reporting for immediate performance feedback. This message-driven approach ensures system responsiveness while maintaining the reliability advantages of actor-based concurrent programming.

---

## Chord Protocol Implementation

The finger table construction forms the backbone of efficient routing, with each node maintaining log₂(N) finger table entries to achieve O(log N) routing performance. Each finger table entry points to the successor of (node_id + 2ⁱ) mod 2ᵐ, creating logarithmic shortcuts across the ring topology. The system uses dynamic hash space sizing, automatically scaling from 3-bit addressing for small networks up to 16-bit addressing for networks with tens of thousands of nodes.

The routing algorithm selects the closest preceding finger for any target key, using modular arithmetic to handle proper ring wraparound scenarios. When a lookup request arrives, the node checks if the key falls within its responsibility range, and if not, forwards the request to the best finger table entry that gets closest to the target. The system includes hop limit detection to prevent infinite routing cycles and ensure request completion.

For distributed storage operations, Put requests route to the responsible node based on key hash values and store string values locally, while Get operations traverse the same routing paths to retrieve values from appropriate network nodes. Each node maintains responsibility for keys in the range (predecessor, node_id], ensuring complete coverage of the key space without overlap between nodes.

---

## Performance Results and Scalability Analysis

### Scaling Performance: 50 to 10,000 Node Networks

**Test Configuration:** 10 requests per node across all network sizes

| **Network Size** | **Average Hops** |
|------------------|-------------------|
| 50 nodes         | 3.97             |
| 100 nodes        | 4.31             |
| 500 nodes        | 6.28             |
| 1,000 nodes      | 6.81             |
| 2,000 nodes      | 7.40             |
| 5,000 nodes      | 7.74             |
| 10,000 nodes     | 8.32             |

The performance results demonstrate excellent logarithmic scaling behavior characteristic of well-implemented distributed hash tables. A 200× increase in network size from 50 to 10,000 nodes results in only a 2.1× increase in average hop count, confirming that the finger table routing mechanism effectively maintains O(log N) performance across dramatic scale increases.

The progression shows remarkably smooth scaling with no performance cliffs or sudden degradation points. Network doublings consistently add approximately 0.5-1 hop on average, validating the mathematical foundations of the Chord protocol. Even at the maximum tested scale of 10,000 nodes, the system maintains practical routing performance with fewer than 9 hops required on average.

This scaling behavior confirms that the finger table construction and routing algorithms work effectively in practice. The sub-linear growth pattern demonstrates that the system successfully avoids the linear search penalties that would occur in simpler peer-to-peer architectures, making it suitable for large-scale distributed applications.

---

## Largest Network Tested

### Maximum Scale Achievement: 10,000 Node Network

The system successfully coordinated 10,000 concurrent peer actors in a single Chord ring, representing a significant achievement in actor-based distributed systems. This massive network processed 100,000 total lookup requests while maintaining the logarithmic routing performance expected from the Chord protocol. The 16-bit hash space provided 65,536 possible node identifiers, giving ample room for the 10,000 active nodes while avoiding excessive collisions.

At this scale, the system demonstrated remarkable stability with no coordination failures, deadlocks, or performance degradation. Each of the 10,000 actors maintained its own message processing loop while participating in the distributed routing algorithm. The memory efficiency remained excellent since each actor only needs to maintain its finger table and local key-value storage, allowing the system to scale to this impressive size on standard hardware.

The real-time result collection mechanism successfully gathered hop count statistics from thousands of concurrent actors, proving that the coordination architecture scales effectively. The 8.32 average hop count achieved at this scale represents excellent practical performance for a 10,000-node distributed hash table, validating both the theoretical foundations and implementation quality of the Chord protocol.

---

## Usage

### Input Format
As specified in requirements: `project3 numNodes numRequests`

**Gleam Implementation:**
```bash
gleam run -- <numNodes> <numRequests>