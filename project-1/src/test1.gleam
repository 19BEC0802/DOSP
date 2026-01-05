import gleam/erlang
import gleam/erlang/process
import gleam/erlang/os
import gleam/erlang/atom
import gleam/float
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/otp/actor

// ============================================================================
// Project: Sums of Consecutive Squares (Actor-based, multi-core)
// Language: Gleam on the BEAM (Erlang VM)
//
// What it does
// ------------
// Given N and k on the command line, find all start indices s in [1..N] such
// that the sum of squares of the k consecutive integers s..s+k-1 is itself a
// perfect square. Each valid s is printed on its own line.
//
// Concurrency model
// -----------------
// * Boss (manager) actor:
//     - Holds a queue of work “chunks” (#(start, end_)) and the fixed k
//     - Assigns one chunk at a time to worker actors
//     - Collects solutions and timing from workers
//     - Stops when all workers finish
// * Worker actors:
//     - Request a chunk, scan the range, report any solutions
//     - Measure busy CPU time (per worker) and report it to the boss
//     - Request the next chunk until no work remains
//
// Work unit (chunk) size
// ----------------------
// * A "work unit" = a contiguous range of starting indices, e.g. #(start, end_)
// * The default chunk size depends on N (see `calculate_chunk_size`), with an
//   environment override: LUKAS_CHUNK=<positive int>.
// * This chunk size is the number of sub-problems a worker processes in one
//   request from the boss (i.e., “work unit size” in the README requirement).
//
// Performance metrics
// -------------------
// * Real time: measured via BEAM monotonic clock around the entire run.
// * CPU time: sum of all workers’ busy durations (in the same units).
// * Ratio = CPU time / Real time ≈ effective number of cores used.
// * Parallel efficiency (%) = Ratio / workers_total * 100.
//
// Worker count
// ------------
// * Automatically detected from BEAM `system_info(logical_processors)`.
// * Can be overridden with LUKAS_WORKERS=<positive int>.
// * Final number of workers used is the min of (#chunks, desired workers).
//
// Math optimization
// -----------------
// * Instead of summing k squares for every s, we use a rolling sum:
//   S(s, k) = sum_{i=s}^{s+k-1} i^2
//   S(s+1, k) = S(s, k) + 2*s*k + k^2
// * We precompute S(start, k) using the closed-form sum of squares up to n:
//   sumsq_upto(n) = n(n+1)(2n+1)/6
// * Perfect-square test done by integer sqrt via binary search.
//
// How to run
// ----------
//   gleam run -- <N> <k>
// Examples:
//   gleam run -- 40 24         # prints: 1
//   LUKAS_CHUNK=2000 gleam run -- 1000000 4
//   LUKAS_WORKERS=16 gleam run -- 1000000 4
//
// ============================================================================

// ---- BEAM monotonic clock ----
@external(erlang, "erlang", "monotonic_time")
fn erl_monotonic_time() -> Int

// === Messages ===
// Message sent from the boss back to the top-level “client” subject to signal
// that the system has finished (so main can exit).
pub type ClientMessage {
  SystemFinished
}

// Messages that workers send to the boss, or the boss expects while managing
// work distribution and solution/timing collection.
pub type BossMessage {
  RequestWork(reply_with: process.Subject(WorkAssignment)) // worker asks for a chunk
  SolutionFound(start_num: Int)                            // worker found a valid start s
  BusyUnits(units: Int)                                    // worker busy time (native units)
  WorkerFinished                                           // worker is done (no more work)
}

// Messages sent to workers to start/stop the work loop.
pub type WorkerMessage {
  StartWorking
  Stop
}

// Messages the boss replies with when a worker requests work.
pub type WorkAssignment {
  ProcessChunk(start: Int, end_: Int, seq_length: Int) // one work unit (inclusive range)
  NoMoreWork                                           // nothing left to do
}

// === State ===
// Boss state: holds the work queue, results, timing, and counters.
pub type BossState {
  BossState(
    client: process.Subject(ClientMessage),
    remaining_chunks: List(#(Int, Int)),  // FIFO list of work units
    seq_length: Int,                       // k
    solutions: List(Int),                  // ALL solutions found (we sort & print at the end)
    live_workers: Int,                     // workers not yet finished
    workers_total: Int,                    // total workers started (for efficiency calc)
    busy_units: Int,                       // accumulated worker busy time (native units)
    units_per_sec: Float,                  // calibration for converting native units -> seconds
    start_time: Int                        // t0 at system start (native units)
  )
}

// Worker state: carries an ID and a handle to talk to the boss.
pub type WorkerState {
  WorkerState(
    id: Int,
    boss: process.Subject(BossMessage)
  )
}

// === Entry Point ===
pub fn main() {
  let args = erlang.start_arguments()
  case parse_arguments(args) {
    Error(message) -> {
      io.println("Error: " <> message)
      io.println("Usage: lukas <max_num> <seq_length>")
    }
    Ok(#(max_num, seq_length)) ->
      run_actor_system(max_num, seq_length)
  }
}

// Parse CLI args: expects exactly two positive integers: N and k.
fn parse_arguments(args: List(String)) -> Result(#(Int, Int), String) {
  case args {
    [max_str, seq_str] ->
      case int.parse(max_str), int.parse(seq_str) {
        Ok(max_num), Ok(seq_length) if max_num > 0 && seq_length > 0 ->
          Ok(#(max_num, seq_length))
        _, _ -> Error("Arguments must be positive integers")
      }
    _ -> Error("Expected exactly 2 arguments: <max_num> <seq_length>")
  }
}

// === System Orchestration ===
// Build chunked work, spawn boss + workers, and block until completion.
// Note: work-unit (chunk) size is chosen by `calculate_chunk_size`, with an
// optional env override LUKAS_CHUNK. Worker count is auto-detected from the
// machine (or overridden by LUKAS_WORKERS).
fn run_actor_system(max_num: Int, seq_length: Int) {
    
  let client = process.new_subject()
  let chunk_size = calculate_chunk_size(max_num)
  let chunks = create_work_chunks(1, max_num, chunk_size)
  let num_workers = pick_num_workers(list.length(chunks))
  
  // Start boss actor (holds shared state & assigns work)
  let assert Ok(boss) = actor.start(
    BossState(
      client: client,
      remaining_chunks: chunks,
      seq_length: seq_length,
      solutions: [],
      live_workers: num_workers,
      workers_total: num_workers,
      busy_units: 0,
      units_per_sec: calibrate_units_per_second(),
      start_time: erl_monotonic_time()
    ),
    handle_boss_message
  )
  
  // Start worker actors and kick off their request-work loop
  list.range(1, num_workers)
  |> list.each(fn(id) {
    let assert Ok(worker) = actor.start(
      WorkerState(id: id, boss: boss),
      handle_worker_message
    )
    
    // Tell worker to start working
    process.send(worker, StartWorking)
    Nil
  })
  
  // Wait for completion signal from boss
  case process.receive(client, 600_000) {
    Ok(SystemFinished) -> Nil
    Error(_) -> {
      io.println("System timed out after 10 minutes")
      Nil
    }
  }
}

// === Boss Actor ===
// Handles worker requests, solution reports, timings, and shutdown.
fn handle_boss_message(
  message: BossMessage, 
  state: BossState
) -> actor.Next(BossMessage, BossState) {
  case message {
    RequestWork(reply_with) -> {
      // Assign one chunk (one work unit) at a time. This keeps the boss simple
      // and allows natural tail balancing as faster workers pull more units.
      case state.remaining_chunks {
        [#(start, end_), ..rest] -> {
          process.send(reply_with, ProcessChunk(start, end_, state.seq_length))
          actor.continue(BossState(..state, remaining_chunks: rest))
        }
        [] -> {
          process.send(reply_with, NoMoreWork)
          actor.continue(state)
        }
      }
    }
    
    SolutionFound(start_num) -> {
      // Collect ALL solutions (we sort + print all at the end).
      let new_solutions = [start_num, ..state.solutions]
      actor.continue(BossState(..state, solutions: new_solutions))
    }
    
    BusyUnits(units) -> {
      // Accumulate worker busy time (native units) to compute CPU time later.
      actor.continue(BossState(..state, busy_units: state.busy_units + units))
    }
    
    WorkerFinished -> {
      // One worker exited; when all are done, print results and metrics.
      let new_live = state.live_workers - 1
      let new_state = BossState(..state, live_workers: new_live)
      
      case new_live == 0 {
        True -> {
          display_all_results(new_state)
          // Signal completion to main process
          process.send(state.client, SystemFinished)
          actor.Stop(process.Normal)
        }
        False -> actor.continue(new_state)
      }
    }
  }
}

// === Worker Actor ===
// Simple driver that starts the "request -> process -> request" loop.
fn handle_worker_message(
  message: WorkerMessage,
  state: WorkerState
) -> actor.Next(WorkerMessage, WorkerState) {
  case message {
    StartWorking -> {
      // Start the work loop by requesting first assignment
      request_and_process_work(state)
      actor.continue(state)
    }
    
    Stop -> {
      actor.Stop(process.Normal)
    }
  }
}

// === Worker Work Loop (recursive function) ===
// Each iteration asks the boss for one work unit, processes it, reports any
// solutions and the busy-time, then repeats until NoMoreWork.
fn request_and_process_work(state: WorkerState) {
  let reply_subject = process.new_subject()
  process.send(state.boss, RequestWork(reply_subject))
  
  case process.receive(reply_subject, 10_000) {
    Ok(ProcessChunk(start, end_, seq_length)) -> {
      let t0 = erl_monotonic_time()
      
      // Process chunk - find ALL solutions in this range using a rolling sum:
      //   S(s+1,k) = S(s,k) + 2*s*k + k^2
      // First sum S(start,k) is computed via closed form:
      //   sumsq_upto(n) = n(n+1)(2n+1)/6
      let k2 = seq_length * seq_length
      let s0 = sumsq_upto(start + seq_length - 1) - sumsq_upto(start - 1)
      
      list.range(start, end_)
      |> list.fold(s0, fn(current_sum, s) {
        case is_perfect_square(current_sum) {
          True -> process.send(state.boss, SolutionFound(s))
          False -> Nil
        }
        current_sum + { 2 * s * seq_length } + k2
      })
      |> fn(_) { Nil }
      
      let t1 = erl_monotonic_time()
      process.send(state.boss, BusyUnits(t1 - t0))
      
      // Request next chunk of work
      request_and_process_work(state)
    }
    
    Ok(NoMoreWork) -> {
      process.send(state.boss, WorkerFinished)
      Nil
    }
    
    Error(_) -> {
      process.send(state.boss, WorkerFinished)
      Nil
    }
  }
}

// === Output Functions ===
// Prints all solutions (sorted), then prints timing & scaling metrics.
// NOTE: If there are no solutions for the given (N, k), prints "No solution found".
fn display_all_results(state: BossState) {
  // Sort solutions and print each on a separate line
  let sorted_solutions = list.sort(state.solutions, int.compare)
  
  case sorted_solutions {
    [] -> io.println("No solution found")
    solutions -> {
      list.each(solutions, fn(solution) {
        io.println(int.to_string(solution))
      })
    }
  }
  
  // Display performance metrics
  let end_time = erl_monotonic_time()
  let real_time = int.to_float(end_time - state.start_time) /. state.units_per_sec
  let cpu_time = int.to_float(state.busy_units) /. state.units_per_sec
  let ratio = cpu_time /. real_time
  let efficiency = { ratio /. int.to_float(state.workers_total) } *. 100.0
  
  io.println("\n=== PERFORMANCE METRICS ===")
  io.println("CPU Time: " <> float.to_string(cpu_time) <> " seconds")
  io.println("Real Time: " <> float.to_string(real_time) <> " seconds")
  io.println("Ratio (CPU Time / Real Time): " <> float.to_string(ratio))
  io.println("Parallel Efficiency: " <> float.to_string(efficiency) <> "%")
  io.println("Total Solutions Found: " <> int.to_string(list.length(sorted_solutions)))
  io.println("=== END METRICS ===")
}

// === Helper Functions (same as before) ===

// Calibrate BEAM native time units to seconds by timing a ~100 ms sleep.
// This makes CPU and real time comparable across macOS/Windows/Linux.
fn calibrate_units_per_second() -> Float {
  let t0 = erl_monotonic_time()
  process.sleep(100)
  let t1 = erl_monotonic_time()
  let per_ms = int.to_float(t1 - t0) /. 100.0
  per_ms *. 1000.0
}

// Closed-form sum of squares up to n: n(n+1)(2n+1)/6
fn sumsq_upto(n: Int) -> Int {
  case n {
    m if m <= 0 -> 0
    m -> m * { m + 1 } * { 2 * m + 1 } / 6
  }
}

// Perfect-square test using an integer sqrt (binary search)
fn is_perfect_square(n: Int) -> Bool {
  case n < 0 {
    True -> False
    False -> {
      let r = int_sqrt(n)
      r * r == n
    }
  }
}

// Integer sqrt via binary search
fn int_sqrt(n: Int) -> Int {
  case n {
    0 -> 0
    1 -> 1
    _ -> sqrt_binary_search(n, 1, n)
  }
}

fn sqrt_binary_search(n: Int, low: Int, high: Int) -> Int {
  case low > high {
    True -> high
    False -> {
      let mid = { low + high } / 2
      let mid_sq = mid * mid
      case mid_sq {
        ms if ms == n -> mid
        ms if ms < n -> sqrt_binary_search(n, mid + 1, high)
        _ -> sqrt_binary_search(n, low, mid - 1)
      }
    }
  }
}

// Create a list of inclusive ranges (#(start, end_)) from 1..N with step=chunk_size.
// This is the “work queue” the boss hands out to workers.
fn create_work_chunks(start: Int, max_num: Int, chunk_size: Int) -> List(#(Int, Int)) {
  case start > max_num {
    True -> []
    False -> {
      let end_ = int.min(start + chunk_size - 1, max_num)
      [#(start, end_), ..create_work_chunks(end_ + 1, max_num, chunk_size)]
    }
  }
}

// Heuristic chunk-size policy with env override LUKAS_CHUNK.
// For N up to 1,000,000 we default to 2,000, which gave strong results in tests.
// For very large N, you can override with LUKAS_CHUNK to sweep for best results.
fn calculate_chunk_size(max_num: Int) -> Int {
  case env_int("LUKAS_CHUNK") {
    option.Some(n) if n > 0 -> n
    _ ->
      case max_num {
        n if n <= 1_000 -> 100
        n if n <= 10_000 -> 500
        n if n <= 1_000_000 -> 2000
        _ -> 10_000
      }
  }
}

// Use BEAM system_info(logical_processors) to detect hardware parallelism.
@external(erlang, "erlang", "system_info")
fn erlang_system_info(atom: atom) -> Int

fn detect_logical_processors() -> Int {
  // This should work on any BEAM system
  erlang_system_info(atom.create_from_string("logical_processors"))
}

// Pick worker count = min(total_chunks, requested).
// Requested = LUKAS_WORKERS (if set) else auto-detected logical processors.
// Keeping workers <= chunks ensures every worker receives at least one unit.
fn pick_num_workers(total_chunks: Int) -> Int {
  let default_workers =
    case env_int("LUKAS_WORKERS") {
      option.Some(n) if n > 0 -> n
      _ -> detect_logical_processors()  // Auto-detect
    }
  int.min(total_chunks, default_workers)
}

// Small utility: read & parse a positive integer from env.
fn env_int(key: String) -> option.Option(Int) {
  case os.get_env(key) {
    Ok(v) ->
      case int.parse(v) {
        Ok(n) -> option.Some(n)
        Error(_) -> option.None
      }
    Error(_) -> option.None
  }
}
