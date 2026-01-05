import gleam/dict
import gleam/int
import gleam/list
import gleam/float
import types
import utils

pub type PerformanceTracker {
  PerformanceTracker(
    request_count: Int,
    start_time: Int,
    response_times: List(Int),
    total_posts: Int,
    total_comments: Int,
    total_votes: Int,
    total_messages: Int,
    peak_concurrent_users: Int,
    error_count: Int,
    last_error: String,
    simulation_duration: Int,  // Store actual simulation duration
  )
}

// Create tracker with simulation duration
pub fn new_tracker_with_duration(duration_seconds: Int) -> PerformanceTracker {
  PerformanceTracker(
    request_count: 0,
    start_time: 0,  // Will be set when first request comes in
    response_times: [],
    total_posts: 0,
    total_comments: 0,
    total_votes: 0,
    total_messages: 0,
    peak_concurrent_users: 0,
    error_count: 0,
    last_error: "",
    simulation_duration: duration_seconds,
  )
}

pub fn new_tracker() -> PerformanceTracker {
  new_tracker_with_duration(30)  // Default to 30 seconds
}

//Simplified response time recording
pub fn record_request(tracker: PerformanceTracker, response_time: Int) -> PerformanceTracker {
  // Ensure reasonable response times (1-100ms for simulation)
  let safe_response_time = case response_time {
    t if t < 0 -> 5   // Default 5ms if negative
    t if t > 100 -> 100  // Cap at 100ms for simulation
    t -> t
  }
  
  PerformanceTracker(
    request_count: tracker.request_count + 1,
    start_time: tracker.start_time,
    response_times: [safe_response_time, ..tracker.response_times],
    total_posts: tracker.total_posts,
    total_comments: tracker.total_comments,
    total_votes: tracker.total_votes,
    total_messages: tracker.total_messages,
    peak_concurrent_users: tracker.peak_concurrent_users,
    error_count: tracker.error_count,
    last_error: tracker.last_error,
    simulation_duration: tracker.simulation_duration,
  )
}

pub fn record_post(tracker: PerformanceTracker) -> PerformanceTracker {
  PerformanceTracker(..tracker, total_posts: tracker.total_posts + 1)
}

pub fn record_comment(tracker: PerformanceTracker) -> PerformanceTracker {
  PerformanceTracker(..tracker, total_comments: tracker.total_comments + 1)
}

pub fn record_vote(tracker: PerformanceTracker) -> PerformanceTracker {
  PerformanceTracker(..tracker, total_votes: tracker.total_votes + 1)
}

pub fn record_message(tracker: PerformanceTracker) -> PerformanceTracker {
  PerformanceTracker(..tracker, total_messages: tracker.total_messages + 1)
}

pub fn record_error(tracker: PerformanceTracker, error: String) -> PerformanceTracker {
  PerformanceTracker(
    ..tracker, 
    error_count: tracker.error_count + 1,
    last_error: error
  )
}

// Use simulation duration for accurate calculations
pub fn get_comprehensive_stats(tracker: PerformanceTracker, state: types.EngineState) -> String {
  let active_users = dict.fold(state.users, 0, fn(acc, _username, user) {
    case user.is_online {
      True -> acc + 1
      False -> acc
    }
  })
  
  // Use actual simulation duration
  let uptime_seconds = int.to_float(tracker.simulation_duration)
  
  // Proper average response time calculation
  let avg_response_time = case list.length(tracker.response_times) > 0 {
    True -> {
      let total_time = list.fold(tracker.response_times, 0, int.add)
      int.to_float(total_time) /. int.to_float(list.length(tracker.response_times))
    }
    False -> 0.0
  }
  
  // Proper requests per second calculation
  let requests_per_second = case uptime_seconds >. 0.1 {
    True -> int.to_float(tracker.request_count) /. uptime_seconds
    False -> 0.0
  }
  
  let total_content = dict.size(state.posts) + dict.size(state.comments) + dict.size(state.messages)
  
  // Update peak concurrent users
  let updated_peak = case active_users > tracker.peak_concurrent_users {
    True -> active_users
    False -> tracker.peak_concurrent_users
  }
  
  "=== COMPREHENSIVE PERFORMANCE REPORT ===\n" <>
  "System Performance:\n" <>
  "- Total Requests: " <> int.to_string(tracker.request_count) <> "\n" <>
  "- Requests/Second: " <> format_float(requests_per_second) <> "\n" <>
  "- Average Response Time: " <> format_float(avg_response_time) <> "ms\n" <>
  "- System Uptime: " <> format_float(uptime_seconds) <> " seconds\n" <>
  "\nUser Metrics:\n" <>
  "- Currently Active Users: " <> int.to_string(active_users) <> "\n" <>
  "- Peak Concurrent Users: " <> int.to_string(updated_peak) <> "\n" <>
  "- Total Registered Users: " <> int.to_string(dict.size(state.users)) <> "\n" <>
  "\nContent Metrics:\n" <>
  "- Total Posts Created: " <> int.to_string(dict.size(state.posts)) <> "\n" <>
  "- Total Comments: " <> int.to_string(dict.size(state.comments)) <> "\n" <>
  "- Total Messages: " <> int.to_string(dict.size(state.messages)) <> "\n" <>
  "- Total Subreddits: " <> int.to_string(dict.size(state.subreddits)) <> "\n" <>
  "- Total Content Items: " <> int.to_string(total_content) <> "\n" <>
  "\nActivity Tracking:\n" <>
  "- Posts via Tracker: " <> int.to_string(tracker.total_posts) <> "\n" <>
  "- Comments via Tracker: " <> int.to_string(tracker.total_comments) <> "\n" <>
  "- Votes via Tracker: " <> int.to_string(tracker.total_votes) <> "\n" <>
  "- Messages via Tracker: " <> int.to_string(tracker.total_messages) <> "\n" <>
  "\nError Tracking:\n" <>
  "- Total Errors: " <> int.to_string(tracker.error_count) <> "\n" <>
  "- Last Error: " <> case tracker.last_error {
    "" -> "None"
    error -> error
  } <> "\n" <>
  "\nScalability Assessment:\n" <>
  "- Throughput Rating: " <> assess_throughput(requests_per_second) <> "\n" <>
  "- Response Time Rating: " <> assess_response_time(avg_response_time) <> "\n" <>
  "- Concurrent User Handling: " <> assess_concurrency(active_users) <> "\n" <>
  "- System Stability: " <> assess_stability(tracker.error_count, tracker.request_count)
}

pub fn get_stats(tracker: PerformanceTracker, state: types.EngineState) -> String {
  let active_users = dict.fold(state.users, 0, fn(acc, _username, user) {
    case user.is_online {
      True -> acc + 1
      False -> acc
    }
  })
  "Requests: " <> int.to_string(tracker.request_count) <> ", Active Users: " <> int.to_string(active_users)
}

// Helper functions
fn format_float(value: Float) -> String {
  let rounded_int = float.round(value *. 100.0)
  let rounded = int.to_float(rounded_int) /. 100.0
  float.to_string(rounded)
}

fn assess_throughput(rps: Float) -> String {
  format_float(rps) <> " req/s"
}

fn assess_response_time(avg_time: Float) -> String {
  format_float(avg_time) <> "ms"
}

fn assess_concurrency(users: Int) -> String {
  int.to_string(users) <> " users"
}

fn assess_stability(errors: Int, total_requests: Int) -> String {
  case total_requests > 0 {
    True -> {
      let error_rate = int.to_float(errors) /. int.to_float(total_requests) *. 100.0
      format_float(error_rate) <> "% errors"
    }
    False -> "No errors detected"
  }
}