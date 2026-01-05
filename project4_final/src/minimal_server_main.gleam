import gleam/io
import gleam/int
import gleam/erlang/process
import minimal_server

pub fn main() {
  io.println("Starting Minimal Reddit REST API Server...")
  io.println("=============================================")
  
  // Try different ports if 8080 is busy
  let ports = [8080, 8081, 8082, 3000, 4000]
  start_with_fallback_ports(ports)
}

fn start_with_fallback_ports(ports: List(Int)) -> Nil {
  case ports {
    [port, ..rest] -> {
      io.println(" Trying to start server on port " <> int.to_string(port) <> "...")
      
      case minimal_server.start_server(port) {
        Ok(_) -> {
          io.println("Server started successfully on http://localhost:" <> int.to_string(port))
          print_usage_guide(port)
          keep_alive()
        }
        Error(err) -> {
          io.println(" Port " <> int.to_string(port) <> " failed: " <> err)
          case rest {
            [] -> {
              io.println(" All ports failed. Please check your system and try again.")
            }
            _ -> {
              io.println(" Trying next port...")
              start_with_fallback_ports(rest)
            }
          }
        }
      }
    }
    [] -> {
      io.println(" No more ports to try")
    }
  }
}

fn print_usage_guide(port: Int) {
  let base_url = "http://localhost:" <> int.to_string(port)
  io.println("")
  io.println(" Quick Start Guide:")
  io.println("====================")
  io.println("1. Health check:")
  io.println("   curl \"" <> base_url <> "/health\"")
  io.println("")
  io.println("2. Create users:")
  io.println("   curl -X POST \"" <> base_url <> "/api/users?username=alice\"")
  io.println("   curl -X POST \"" <> base_url <> "/api/users?username=bob\"")
  io.println("")
  io.println("3. Create subreddit:")
  io.println("   curl -X POST \"" <> base_url <> "/api/subreddits?name=tech&creator=alice\"")
  io.println("")
  io.println("4. Join subreddit:")
  io.println("   curl -X POST \"" <> base_url <> "/api/subreddits/tech/join?username=alice\"")
  io.println("   curl -X POST \"" <> base_url <> "/api/subreddits/tech/join?username=bob\"")
  io.println("")
  io.println("5. Create post:")
  io.println("   curl -X POST \"" <> base_url <> "/api/posts?author=alice&subreddit=tech&content=Hello\"")
  io.println("")
  io.println("6. Vote on post:")
  io.println("   curl -X POST \"" <> base_url <> "/api/posts/post_123/vote?username=bob&vote_type=upvote\"")
  io.println("")
  io.println(" Press Ctrl+C to stop the server")
  io.println("")
}

fn keep_alive() {
  process.sleep(1000)
  keep_alive()
}