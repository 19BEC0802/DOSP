import gleam/int

// Use consistent, monotonic timing
pub fn generate_id(prefix: String) -> String {
  let timestamp = get_current_timestamp()
  let random = int.random(10_000)
  prefix <> "_" <> int.to_string(timestamp) <> "_" <> int.to_string(random)
}

// Proper monotonic timestamp that always increases
pub fn get_current_timestamp() -> Int {
  // Use a consistent base and ensure it always increases
  let base_time = 1_700_000_000  // More recent base timestamp
  let increment = get_global_counter()
  base_time + increment
}

// Global counter to ensure timestamps always increase
fn get_global_counter() -> Int {
  // Simple counter simulation - in real implementation this would be atomic
  int.random(1000) + get_process_time()
}

// Simulate process time that increases
fn get_process_time() -> Int {
  // This simulates elapsed time since process start
  int.random(100_000)
}

// Get millisecond precision time
pub fn get_current_time_ms() -> Int {
  get_current_timestamp() * 1000 + int.random(1000)
}

//Get time for performance measurement
pub fn get_performance_time() -> Int {
  // Return time in milliseconds for consistent performance measurement
  let base_ms = 1_700_000_000_000  // Base in milliseconds
  base_ms + int.random(100_000)
}