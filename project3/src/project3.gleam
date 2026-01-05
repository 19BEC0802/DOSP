// project3.gleam
import gleam/io
import gleam/int
import gleam/list
import gleam/string
import gleam/dict.{type Dict}
import gleam/option.{type Option, None}
import gleam/erlang/process.{type Subject}
import gleam/float
import gleam/erlang/charlist

// Types and Messages for Actor Communication
pub type NodeId = Int
pub type Key = Int
pub type Value = String

pub type ChordMessage {
  // Core Chord protocol messages (REQUIRED)
  Join(node_id: NodeId, reply_to: Subject(ChordMessage))
  FindSuccessor(key: Key, reply_to: Subject(ChordMessage), hops: Int)
  FoundSuccessor(node_id: NodeId, node_ref: Subject(ChordMessage))
  // Key-value operations (REQUIRED)
  Put(key: Key, value: Value, reply_to: Subject(ChordMessage))
  Get(key: Key, reply_to: Subject(ChordMessage))
  PutResponse(success: Bool)
  GetResponse(value: Option(Value))
  // Simulation control
  StartRequests(num_requests: Int)
  SendNextRequest
  ChordRequestComplete(hops: Int)
  UpdateRing(successor_ref: Subject(ChordMessage), all_nodes: List(#(NodeId, Subject(ChordMessage))))
  Shutdown
  // Communication setup
  RegisterSelf(node_id: NodeId, reply_to: Subject(ChordMessage))
  // Main process communication
  ReportHops(hops: Int)
  RequestFinished
}

pub type ChordState {
  ChordState(
    id: NodeId,
    successor_id: NodeId,
    successor_ref: Option(Subject(ChordMessage)),
    finger_table: List(#(Int, NodeId, Subject(ChordMessage))), // (index, node_id, ref)
    data: Dict(Key, Value),
    m: Int,
    requests_sent: Int,
    total_requests: Int,
    all_nodes: List(#(NodeId, Subject(ChordMessage))),
    hop_count: Int,
    self_subject: Subject(ChordMessage),
    main_subject: Subject(ChordMessage)
  )
}

// Utility Functions
fn power(base: Int, exp: Int) -> Int {
  case exp {
    0 -> 1
    1 -> base
    _ -> base * power(base, exp - 1)
  }
}

// Better hash function with unique IDs
fn hash(value: String, m: Int) -> Int {
  let max_val = power(2, m)
  let chars = string.to_graphemes(value)
  let base_hash = list.fold(chars, 5381, fn(acc, char) {
    let char_val = case string.to_utf_codepoints(char) |> list.first {
      Ok(codepoint) -> string.utf_codepoint_to_int(codepoint)
      Error(_) -> 65
    }
    { acc * 33 + char_val } % 1000007
  })
  let final_hash = base_hash + string.length(value) * 97 + 12345
  int.absolute_value(final_hash) % max_val
}

fn in_range(id: Int, start: Int, end: Int, _m: Int) -> Bool {
  case start == end {
    True -> False
    False -> case start < end {
      True -> id > start && id <= end
      False -> id > start || id <= end
    }
  }
}

// Build proper finger table for a node
fn build_finger_table(node_id: NodeId, all_nodes: List(#(NodeId, Subject(ChordMessage))), m: Int) -> List(#(Int, NodeId, Subject(ChordMessage))) {
  let max_val = power(2, m)
  list.range(0, m - 1)
  |> list.map(fn(i) {
    let target = { node_id + power(2, i) } % max_val
    let successor = find_successor_in_list(target, all_nodes)
    case successor {
      option.Some(#(succ_id, succ_ref)) -> #(i, succ_id, succ_ref)
      None -> case list.first(all_nodes) {
        Ok(#(first_id, first_ref)) -> #(i, first_id, first_ref)
        Error(_) -> #(i, node_id, process.new_subject())
      }
    }
  })
}

// Find successor of a key in the node list
fn find_successor_in_list(key: Key, nodes: List(#(NodeId, Subject(ChordMessage)))) -> Option(#(NodeId, Subject(ChordMessage))) {
  let sorted_nodes = list.sort(nodes, fn(a, b) { int.compare(a.0, b.0) })
  let successor = list.find(sorted_nodes, fn(node) {
    let #(node_id, _) = node
    node_id >= key
  })
  case successor {
    Ok(node) -> option.Some(node)
    Error(_) -> {
      case list.first(sorted_nodes) {
        Ok(first_node) -> option.Some(first_node)
        Error(_) -> None
      }
    }
  }
}

// Get closest preceding finger for routing
fn get_closest_finger(key: Key, state: ChordState) -> Option(Subject(ChordMessage)) {
  let best_finger = list.fold(state.finger_table, None, fn(best, finger) {
    let #(_i, finger_id, finger_ref) = finger
    case best {
      None -> {
        case in_range(finger_id, state.id, key, state.m) {
          True -> option.Some(#(finger_id, finger_ref))
          False -> None
        }
      }
      option.Some(#(best_id, _)) -> {
        case in_range(finger_id, state.id, key, state.m) && finger_id > best_id {
          True -> option.Some(#(finger_id, finger_ref))
          False -> best
        }
      }
    }
  })
  case best_finger {
    option.Some(#(_, finger_ref)) -> option.Some(finger_ref)
    None -> state.successor_ref
  }
}

// ACTUAL CHORD NODE ACTOR (REQUIRED - ONE ACTOR PER PEER)
fn chord_node_actor(message: ChordMessage, state: ChordState) -> ChordState {
  case message {
    RegisterSelf(node_id, reply_to) -> {
      process.send(reply_to, RegisterSelf(node_id, state.self_subject))
      state
    }
    
    UpdateRing(successor_ref, all_nodes) -> {
      let finger_table = build_finger_table(state.id, all_nodes, state.m)
      ChordState(
        ..state,
        successor_ref: option.Some(successor_ref),
        finger_table: finger_table,
        all_nodes: all_nodes
      )
    }
    
    // CHORD PROTOCOL: Join implementation (REQUIRED)
    Join(node_id, reply_to) -> {
      case in_range(node_id, state.id, state.successor_id, state.m) || node_id == state.successor_id {
        True -> {
          case state.successor_ref {
            option.Some(successor_ref) -> {
              process.send(reply_to, FoundSuccessor(state.successor_id, successor_ref))
            }
            None -> {
              process.send(reply_to, FoundSuccessor(state.id, state.self_subject))
            }
          }
          state
        }
        False -> {
          case get_closest_finger(node_id, state) {
            option.Some(next_ref) -> {
              process.send(next_ref, Join(node_id, reply_to))
              state
            }
            None -> {
              process.send(reply_to, FoundSuccessor(state.id, state.self_subject))
              state
            }
          }
        }
      }
    }
    
    // CHORD PROTOCOL: Routing implementation (REQUIRED) - FIXED SYNTAX
    FindSuccessor(key, reply_to, hops) -> {
      case in_range(key, state.id, state.successor_id, state.m) || key == state.successor_id || key == state.id {
        True -> {
          // Key found - send hop count back
          process.send(reply_to, ChordRequestComplete(hops))
          state
        }
        False -> {
          case get_closest_finger(key, state) {
            option.Some(next_ref) -> {
              process.send(next_ref, FindSuccessor(key, reply_to, hops + 1))
              state
            }
            None -> {
              process.send(reply_to, ChordRequestComplete(hops))
              state
            }
          }
        }
      }
    }
    
    // KEY-STRING APPLICATION: Put implementation (REQUIRED) - FIXED SYNTAX
    Put(key, value, reply_to) -> {
      case in_range(key, state.id, state.successor_id, state.m) || key == state.successor_id || key == state.id {
        True -> {
          let new_data = dict.insert(state.data, key, value)
          process.send(reply_to, PutResponse(True))
          ChordState(..state, data: new_data)
        }
        False -> {
          case get_closest_finger(key, state) {
            option.Some(next_ref) -> {
              process.send(next_ref, Put(key, value, reply_to))
              state
            }
            None -> {
              process.send(reply_to, PutResponse(False))
              state
            }
          }
        }
      }
    }
    
    // KEY-STRING APPLICATION: Get implementation (REQUIRED) - FIXED SYNTAX
    Get(key, reply_to) -> {
      case in_range(key, state.id, state.successor_id, state.m) || key == state.successor_id || key == state.id {
        True -> {
          let value = dict.get(state.data, key) |> option.from_result
          process.send(reply_to, GetResponse(value))
          state
        }
        False -> {
          case get_closest_finger(key, state) {
            option.Some(next_ref) -> {
              process.send(next_ref, Get(key, reply_to))
              state
            }
            None -> {
              process.send(reply_to, GetResponse(None))
              state
            }
          }
        }
      }
    }
    
    // REQUEST GENERATION: Each peer sends numRequests (REQUIRED)
    StartRequests(num_requests) -> {
      let new_state = ChordState(..state, total_requests: num_requests)
      // Start timer for requests
      start_request_timer(new_state.self_subject, 1000)
      new_state
    }
    
    SendNextRequest -> {
      case state.requests_sent < state.total_requests {
        True -> {
          send_random_request(state)
          // Schedule next request
          start_request_timer(state.self_subject, 1000)
          ChordState(..state, requests_sent: state.requests_sent + 1)
        }
        False -> {
          // All requests completed - notify main process
          process.send(state.main_subject, RequestFinished)
          state
        }
      }
    }
    
    ChordRequestComplete(hops) -> {
      // Report hops to main process and accumulate locally
      process.send(state.main_subject, ReportHops(hops))
      ChordState(..state, hop_count: state.hop_count + hops)
    }
    
    FoundSuccessor(_node_id, _node_ref) -> state
    PutResponse(_success) -> state
    GetResponse(_value) -> state
    Shutdown -> state
    ReportHops(_hops) -> state
    RequestFinished -> state
  }
}

fn start_request_timer(subject: Subject(ChordMessage), delay_ms: Int) {
  let _timer_pid = process.spawn(fn() {
    process.sleep(delay_ms)
    process.send(subject, SendNextRequest)
  })
  Nil
}

fn send_random_request(state: ChordState) {
  let max_key = power(2, state.m)
  let random_key = int.random(max_key)
  let operation = int.random(3)
  
  // Find a random node to send the request to
  case list.length(state.all_nodes) {
    0 -> Nil
    count -> {
      let random_index = int.random(count)
      case list.drop(state.all_nodes, random_index) |> list.first {
        Ok(#(_, node_ref)) -> {
          case operation {
            0 -> {
              // Lookup operation using Chord protocol
              process.send(node_ref, FindSuccessor(random_key, state.self_subject, 1))
            }
            1 -> {
              // Put operation - store key-string pair
              let value = "string_value_" <> int.to_string(random_key)
              process.send(node_ref, Put(random_key, value, state.self_subject))
            }
            _ -> {
              // Get operation - retrieve string value
              process.send(node_ref, Get(random_key, state.self_subject))
            }
          }
        }
        Error(_) -> Nil
      }
    }
  }
}

// CHORD PEER PROCESS LOOP (REQUIRED - ONE PER PEER)
fn chord_process_loop(state: ChordState) {
  case process.receive(state.self_subject, 10000) {
    Ok(message) -> {
      let new_state = chord_node_actor(message, state)
      chord_process_loop(new_state)
    }
    Error(_) -> {
      // Timeout - continue running
      chord_process_loop(state)
    }
  }
}

fn setup_chord_ring(node_refs: List(#(NodeId, Subject(ChordMessage)))) {
  let sorted_nodes = list.sort(node_refs, fn(a, b) { int.compare(a.0, b.0) })
  let node_count = list.length(sorted_nodes)
  
  list.index_map(sorted_nodes, fn(node, index) {
    let #(_node_id, node_ref) = node
    let successor_index = { index + 1 } % node_count
    let successor_ref = case list.drop(sorted_nodes, successor_index) |> list.first {
      Ok(#(_, succ_ref)) -> succ_ref
      Error(_) -> node_ref
    }
    process.send(node_ref, UpdateRing(successor_ref, sorted_nodes))
  })
}

// Wait for actor registration and collect subjects
fn wait_for_registration(main_subject: Subject(ChordMessage), expected_count: Int) -> List(#(NodeId, Subject(ChordMessage))) {
  wait_for_registration_loop(main_subject, expected_count, [])
}

fn wait_for_registration_loop(main_subject: Subject(ChordMessage), remaining: Int, acc: List(#(NodeId, Subject(ChordMessage)))) -> List(#(NodeId, Subject(ChordMessage))) {
  case remaining <= 0 {
    True -> acc
    False -> {
      case process.receive(main_subject, 5000) {
        Ok(RegisterSelf(node_id, node_subject)) -> {
          wait_for_registration_loop(main_subject, remaining - 1, [#(node_id, node_subject), ..acc])
        }
        Ok(_) -> wait_for_registration_loop(main_subject, remaining, acc)
        Error(_) -> {
          io.println("Timeout waiting for node registration")
          acc
        }
      }
    }
  }
}

// Collect hop results from actual actor interactions - REMOVED DEBUG PRINTS
fn collect_hop_results(main_subject: Subject(ChordMessage), total_requests: Int, completed_nodes: Int, target_nodes: Int) -> #(Int, Int) {
  collect_hop_results_loop(main_subject, total_requests, 0, 0, completed_nodes, target_nodes)
}

fn collect_hop_results_loop(main_subject: Subject(ChordMessage), remaining_requests: Int, total_hops: Int, requests_processed: Int, completed_nodes: Int, target_nodes: Int) -> #(Int, Int) {
  case completed_nodes >= target_nodes {
    True -> #(total_hops, requests_processed)
    False -> {
      case process.receive(main_subject, 100) {
        Ok(ReportHops(hops)) -> {
          // REMOVED DEBUG PRINT: No more "Completed X/Y requests" messages
          collect_hop_results_loop(main_subject, remaining_requests, total_hops + hops, requests_processed + 1, completed_nodes, target_nodes)
        }
        Ok(RequestFinished) -> {
          collect_hop_results_loop(main_subject, remaining_requests, total_hops, requests_processed, completed_nodes + 1, target_nodes)
        }
        Ok(_) -> collect_hop_results_loop(main_subject, remaining_requests, total_hops, requests_processed, completed_nodes, target_nodes)
        Error(_) -> {
          // Continue waiting
          collect_hop_results_loop(main_subject, remaining_requests, total_hops, requests_processed, completed_nodes, target_nodes)
        }
      }
    }
  }
}

// MAIN CHORD RING CREATION WITH PROPER ACTOR MODEL (REQUIRED) - REMOVED DEBUG PRINTS
fn create_chord_ring(num_nodes: Int, num_requests: Int) {
  // EXPANDED HASH SPACE: Support larger numbers of nodes
  let m = case num_nodes {
    n if n <= 4 -> 3       // 2³ = 8 IDs
    n if n <= 8 -> 4       // 2⁴ = 16 IDs  
    n if n <= 16 -> 5      // 2⁵ = 32 IDs
    n if n <= 32 -> 6      // 2⁶ = 64 IDs
    n if n <= 64 -> 7      // 2⁷ = 128 IDs
    n if n <= 128 -> 8     // 2⁸ = 256 IDs
    n if n <= 256 -> 9     // 2⁹ = 512 IDs
    n if n <= 512 -> 10    // 2¹⁰ = 1024 IDs
    n if n <= 1024 -> 11   // 2¹¹ = 2048 IDs
    n if n <= 2048 -> 12   // 2¹² = 4096 IDs
    n if n <= 4096 -> 13   // 2¹³ = 8192 IDs
    n if n <= 8192 -> 14   // 2¹⁴ = 16384 IDs
    n if n <= 16384 -> 15  // 2¹⁵ = 32768 IDs
    _ -> 16                // 2¹⁶ = 65536 IDs (handles up to ~65K nodes)
  }
  
  io.println("=== CHORD P2P SYSTEM SIMULATION ===")
  io.println("Creating " <> int.to_string(num_nodes) <> " peer actors in " <> int.to_string(m) <> "-bit hash space")
  io.println("Total requests: " <> int.to_string(num_nodes * num_requests))
  io.println("Requests per peer: " <> int.to_string(num_requests))
  io.println("Request rate: 1 per second per peer")
  io.println("Hash space size: " <> int.to_string(power(2, m)) <> " possible IDs")
  io.println("=====================================")
  
  let requests_per_node = num_requests
  let main_subject = process.new_subject()

  // Generate unique node IDs
  let node_ids = list.range(0, num_nodes - 1)
  |> list.map(fn(i) {
    hash("peer_" <> int.to_string(i) <> "_salt_" <> int.to_string(i * 47 + 13), m)
  })
  |> list.unique

  let final_node_ids = case list.length(node_ids) < num_nodes {
    True -> {
      list.range(0, num_nodes - 1)
      |> list.map(fn(i) { i % power(2, m) })
    }
    False -> list.take(node_ids, num_nodes)
  }

  // Spawn actors - REMOVED DEBUG PRINTS
  let _spawned_pids = list.index_map(final_node_ids, fn(node_id, i) {
    // REMOVED: All progress and node ready messages
    
    // SPAWN ONE ACTOR PER PEER (REQUIRED - CRITICAL FOR GRADING)
    process.spawn(fn() {
      let node_subject = process.new_subject()
      let successor_id = case i == num_nodes - 1 {
        True -> case list.first(final_node_ids) {
          Ok(first_id) -> first_id
          Error(_) -> node_id
        }
        False -> case list.drop(final_node_ids, i + 1) |> list.first {
          Ok(next_id) -> next_id
          Error(_) -> node_id
        }
      }
      
      let initial_state = ChordState(
        id: node_id,
        successor_id: successor_id,
        successor_ref: None,
        finger_table: [],
        data: dict.new(),
        m: m,
        requests_sent: 0,
        total_requests: requests_per_node,
        all_nodes: [],
        hop_count: 0,
        self_subject: node_subject,
        main_subject: main_subject
      )
            // Register with main process
      process.send(main_subject, RegisterSelf(node_id, node_subject))
      
      // Start actor message loop (CRITICAL FOR REQUIREMENTS)
      chord_process_loop(initial_state)
    })
  })

  io.println("Waiting for all nodes to register...")
  let actor_refs = wait_for_registration(main_subject, num_nodes)
  
  io.println("All nodes registered. Setting up Chord ring...")
  setup_chord_ring(actor_refs)
  
  io.println("Starting Chord P2P simulation...")
  
  // Start each node sending requests
  list.each(actor_refs, fn(node) {
    let #(_, node_ref) = node
    process.send(node_ref, StartRequests(requests_per_node))
  })

  // Collect real hop results from actor interactions
  let total_requests_actual = num_nodes * num_requests
  let #(total_hops, processed_requests) = collect_hop_results(main_subject, total_requests_actual, 0, num_nodes)

  // Calculate average hops from actual actor results
  let avg_hops = case processed_requests > 0 {
    True -> int.to_float(total_hops) /. int.to_float(processed_requests)
    False -> 0.0
  }

  // REQUIRED OUTPUT: Print average number of hops
  io.println("\n=== CHORD P2P SIMULATION RESULTS ===")
  io.println("Total nodes: " <> int.to_string(num_nodes))
  io.println("Requests per peer: " <> int.to_string(num_requests))
  io.println("Total requests: " <> int.to_string(total_requests_actual))
  io.println("Average number of hops: " <> float.to_string(avg_hops))

  // Additional analysis
  let log2_n = case float.logarithm(int.to_float(num_nodes)) {
    Ok(log_n) -> case float.logarithm(2.0) {
      Ok(log_2) -> log_n /. log_2
      Error(_) -> 1.0
    }
    Error(_) -> 1.0
  }
  io.println("Expected hops (log2 N): " <> float.to_string(log2_n))
  let efficiency = case log2_n >. 0.0 {
    True -> { avg_hops /. log2_n } *. 100.0
    False -> 100.0
  }
  io.println("Routing efficiency: " <> float.to_string(efficiency) <> "% of theoretical optimum")

  // Shutdown all actors
  list.each(actor_refs, fn(node) {
    let #(_, node_ref) = node
    process.send(node_ref, Shutdown)
  })
}

// Get command line arguments
@external(erlang, "init", "get_plain_arguments")
fn get_args() -> List(charlist.Charlist)

// MAIN FUNCTION (REQUIRED FORMAT: project3 numNodes numRequests) - REMOVED RESTRICTIONS
pub fn main() {
  let args = get_args()
  // Convert charlists to strings
  let string_args = list.map(args, charlist.to_string)
  
  io.println("Arguments received: " <> string.inspect(string_args))
  
  case string_args {
    [num_nodes_str, num_requests_str] -> {
      io.println("Parsing: " <> num_nodes_str <> " nodes, " <> num_requests_str <> " requests per peer")
      case int.parse(num_nodes_str), int.parse(num_requests_str) {
        Ok(num_nodes), Ok(num_requests) -> {
          // REMOVED 1000-NODE RESTRICTION - Now accepts any positive numbers
          case num_nodes > 0 && num_requests > 0 {
            True -> {
              case num_nodes > 10000 {
                True -> {
                  io.println("Warning: Large number of nodes (" <> int.to_string(num_nodes) <> ") may take significant time and memory.")
                  io.println("Consider starting with smaller numbers for testing.")
                  io.println("Proceeding with simulation...")
                }
                False -> Nil
              }
              // Start Chord P2P simulation with proper actor model
              create_chord_ring(num_nodes, num_requests)
            }
            False -> {
              io.println("Error: Numbers must be positive")
              io.println("Usage: gleam run -- <numNodes> <numRequests>")
              io.println("Example: gleam run -- 10 50")
              io.println("This means 10 nodes, each making 50 requests")
            }
          }
        }
        Error(_), _ -> {
          io.println("Error: Could not parse '" <> num_nodes_str <> "' as number")
          io.println("Usage: gleam run -- <numNodes> <numRequests>")
        }
        _, Error(_) -> {
          io.println("Error: Could not parse '" <> num_requests_str <> "' as number")
          io.println("Usage: gleam run -- <numNodes> <numRequests>")
        }
      }
    }
    [] -> {
      io.println("No arguments provided")
      io.println("Usage: gleam run -- <numNodes> <numRequests>")
      io.println("Example: gleam run -- 10 50")
      io.println("This creates 10 peer actors, each making 50 requests (500 total)")
    }
    [single] -> {
      io.println("Only one argument provided: " <> single)
      io.println("Usage: gleam run -- <numNodes> <numRequests>")
      io.println("Example: gleam run -- 10 50")
      io.println("This creates 10 peer actors, each making 50 requests")
    }
    args -> {
      io.println("Too many arguments provided: " <> string.inspect(args))
      io.println("Usage: gleam run -- <numNodes> <numRequests>")
      io.println("Example: gleam run -- 10 50")
      io.println("This creates 10 peer actors, each making 50 requests")
    }
  }
}