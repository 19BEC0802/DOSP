import actor
import topology
import gleam/int
import gleam/string
import gleam/list
import gleam/io

@external(erlang, "init", "get_plain_arguments")
fn get_args() -> List(String)

@external(erlang, "timer", "sleep")
fn sleep(milliseconds: Int) -> Nil

@external(erlang, "erlang", "list_to_integer")
fn erlang_list_to_integer(char_list: List(Int)) -> Int

@external(erlang, "unicode", "characters_to_list")
fn string_to_char_list(s: String) -> List(Int)

@external(erlang, "os", "timestamp")
fn get_timestamp() -> #(Int, Int, Int)

fn get_current_time_millis() -> Int {
  let #(mega, sec, micro) = get_timestamp()
  mega * 1000000000 + sec * 1000 + micro / 1000
}

fn detect_algorithm(s: String) -> String {
  let chars = string_to_char_list(string.trim(s))
  case chars {
    [103, 111, 115, 115, 105, 112] -> "gossip"
    [112, 117, 115, 104, 45, 115, 117, 109] -> "push-sum"
    _ -> {
      case contains_gossip(chars) {
        True -> "gossip"
        False -> case contains_push(chars) {
          True -> "push-sum"
          False -> "unknown"
        }
      }
    }
  }
}

fn contains_gossip(chars: List(Int)) -> Bool {
  case chars {
    [] -> False
    [103, 111, 115, 115, 105, 112, ..] -> True
    [_, ..rest] -> contains_gossip(rest)
  }
}

fn contains_push(chars: List(Int)) -> Bool {
  case chars {
    [] -> False
    [112, 117, 115, 104, ..] -> True
    [_, ..rest] -> contains_push(rest)
  }
}

fn parse_integer(s: String) -> Result(Int, Nil) {
  let trimmed = string.trim(s)
  case trimmed {
    "" -> Error(Nil)
    _ -> {
      let char_list = string_to_char_list(trimmed)
      case char_list {
        [] -> Error(Nil)
        _ -> {
          case all_digits(char_list) {
            True -> Ok(erlang_list_to_integer(char_list))
            False -> Error(Nil)
          }
        }
      }
    }
  }
}

fn all_digits(char_list: List(Int)) -> Bool {
  case char_list {
    [] -> True
    [char, ..rest] -> case char >= 48 && char <= 57 {
      True -> all_digits(rest)
      False -> False
    }
  }
}

pub fn main() {
  let args = get_args()
  case args {
    [num_nodes_str, topology_str, algorithm_str] -> {
      case parse_integer(num_nodes_str) {
        Ok(num_nodes) -> {
          let clean_topology = string.trim(topology_str)
          let clean_algorithm = string.trim(algorithm_str)
          let detected_algorithm = detect_algorithm(clean_algorithm)
          
          io.println("=== Gossip Protocol Simulation ===")
          io.print("Nodes: ")
          io.print(int.to_string(num_nodes))
          io.print(", Topology: ")
          io.print(clean_topology)
          io.print(", Algorithm: ")
          io.print(clean_algorithm)
          io.print(" (detected: ")
          io.print(detected_algorithm)
          io.println(")")
          
          io.println("Running simulation...")
          
          let start_time = get_current_time_millis()
          let result = run_simulation(num_nodes, clean_topology, detected_algorithm)
          let end_time = get_current_time_millis()
          
          print_results(result, end_time - start_time)
        }
        Error(_) -> io.println("Invalid number of nodes")
      }
    }
    _ -> io.println("Usage: gleam run -- <numNodes> <topology> <algorithm>")
  }
}

pub type SimulationResult {
  SimulationResult(
    converged: Int,
    total: Int,
    rounds: Int
  )
}

fn run_simulation(num_nodes: Int, topology: String, algorithm: String) -> SimulationResult {
  let neighbors = topology.build_topology(num_nodes, topology)
  
  case algorithm {
    "gossip" -> run_gossip_simulation(num_nodes, neighbors)
    "push-sum" -> run_push_sum_simulation(num_nodes, neighbors)
    _ -> {
      io.print("Unknown algorithm: ")
      io.println(algorithm)
      SimulationResult(0, num_nodes, 0)
    }
  }
}

fn run_gossip_simulation(num_nodes: Int, neighbors: List(List(Int))) -> SimulationResult {
  let actor_pids = actor.spawn_gossip_actors(num_nodes, neighbors)
  
  case actor_pids {
    [first_actor, ..] -> {
      actor.send_gossip_rumor(first_actor, "initial_rumor")
    }
    [] -> Nil
  }
  
  let result = monitor_convergence_silently(actor_pids, 0, "gossip", num_nodes)
  actor.terminate_all_actors(actor_pids)
  result
}

fn run_push_sum_simulation(num_nodes: Int, neighbors: List(List(Int))) -> SimulationResult {
  let actor_pids = actor.spawn_push_sum_actors(num_nodes, neighbors)
  
  case actor_pids {
    [first_actor, ..] -> {
      actor.trigger_push_sum(first_actor)
    }
    [] -> Nil
  }
  
  let result = monitor_convergence_silently(actor_pids, 0, "push-sum", num_nodes)
  actor.terminate_all_actors(actor_pids)
  result
}

fn monitor_convergence_silently(actor_pids: List(actor.ActorPid), rounds: Int, algorithm: String, num_nodes: Int) -> SimulationResult {
  sleep(100)
  
  let converged_count = case algorithm {
    "gossip" -> actor.count_gossip_converged(actor_pids)
    "push-sum" -> actor.count_push_sum_converged(actor_pids)
    _ -> 0
  }
  let total = list.length(actor_pids)
  
  case converged_count >= total {
    True -> SimulationResult(converged_count, total, rounds)
    False -> {
      let timeout_limit = calculate_dynamic_timeout(num_nodes, algorithm, converged_count)
      
      case rounds >= timeout_limit {
        True -> SimulationResult(converged_count, total, rounds)
        False -> monitor_convergence_silently(actor_pids, rounds + 1, algorithm, num_nodes)
      }
    }
  }
}

fn calculate_dynamic_timeout(num_nodes: Int, algorithm: String, current_converged: Int) -> Int {
  let base_limit = case algorithm {
    "gossip" -> num_nodes * 8
    "push-sum" -> num_nodes * 20
    _ -> num_nodes * 10
  }
  
  let progress_bonus = case current_converged > 0 {
    True -> base_limit / 2
    False -> 0
  }
  
  base_limit + progress_bonus
}

fn print_results(result: SimulationResult, actual_time_ms: Int) {
  let numerator = result.converged * 100
  let convergence_rate = case result.total {
    0 -> 0
    _ -> numerator / result.total
  }
  
  io.println("=== FINAL RESULTS ===")
  io.print("Converged: ")
  io.print(int.to_string(result.converged))
  io.print("/")
  io.print(int.to_string(result.total))
  io.print(" (")
  io.print(int.to_string(convergence_rate))
  io.print("%) | Rounds: ")
  io.print(int.to_string(result.rounds))
  io.print(" | Time: ")
  io.print(int.to_string(actual_time_ms))
  io.println(" ms")
}