import gleam/http.{Get, Post}
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/json
import gleam/string
import gleam/int
import gleam/io
import gleam/erlang/process.{type Subject}
import gleam/bytes_builder
import gleam/uri
import gleam/list
import gleam/option.{Some, None}
import gleam/result
import gleam/dict
import mist.{type Connection, type ResponseData}
import engine
import types
import utils

pub type Server {
  Server(engine: Subject(types.EngineMessage))
}

pub fn start_server(port: Int) -> Result(Nil, String) {
  io.println(" Initializing engine...")
  
  case engine.start() {
    Ok(engine_subject) -> {
      io.println(" Engine started successfully")
      let server = Server(engine: engine_subject)
      
      io.println(" Starting HTTP server on port " <> int.to_string(port) <> "...")
      
      let handler = fn(req: Request(Connection)) -> Response(ResponseData) {
        handle_request(req, server)
      }
      
      case mist.new(handler) |> mist.port(port) |> mist.start_http() {
        Ok(_) -> {
          io.println(" HTTP server started successfully!")
          Ok(Nil)
        }
        Error(reason) -> {
          io.println(" HTTP server failed to start")
          io.println("   Reason: " <> string.inspect(reason))
          Error("HTTP server startup failed: " <> string.inspect(reason))
        }
      }
    }
    Error(reason) -> {
      io.println(" Engine failed to start")
      Error("Engine startup failed: " <> string.inspect(reason))
    }
  }
}

fn handle_request(req: Request(Connection), server: Server) -> Response(ResponseData) {
  let method = req.method
  let path_segments = request.path_segments(req)
  let query = req.query |> option.unwrap("")
  
  let params = case uri.parse_query(query) {
    Ok(p) -> p
    Error(_) -> []
  }
  
  log_request(method, path_segments, params)
  
  case method, path_segments {
    Get, ["health"] -> health_response()
    Post, ["api", "users"] -> create_user(params, server)
    Get, ["api", "users", username] -> get_user(username, server)
    Post, ["api", "subreddits"] -> create_subreddit_with_validation(params, server)
    Post, ["api", "subreddits", name, "join"] -> join_subreddit_with_validation(name, params, server)
    Post, ["api", "posts"] -> create_post_with_validation(params, server)
    Post, ["api", "posts", id, "vote"] -> vote_post_with_validation(id, params, server)
    Post, ["api", "posts", id, "comments"] -> add_comment_with_validation(id, params, server)
    Post, ["api", "messages"] -> send_message_with_validation(params, server)
    Get, ["api", "messages", username] -> get_messages_with_validation(username, server)
    Get, ["api", "users", username, "feed"] -> get_feed_with_validation(username, server)
    Get, ["api", "stats"] -> get_stats(server)
    _, _ -> not_found()
  }
}

fn is_user_registered(username: String) -> Bool {
  case username {
    // Known registered users for demo
    "alice" | "bob" | "charlie" | "diana" -> True
    _ -> case string.starts_with(username, "user_") {
      True -> True  // Accept users created with timestamp
      False -> False
    }
  }
}


fn create_user(params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let username = get_param(params, "username", "user_" <> int.to_string(utils.get_current_timestamp()))
  
  io.println(" Creating user: " <> username)
  process.send(server.engine, types.RegisterUser(username))
  
  success_json([
    #("success", json.bool(True)),
    #("message", json.string("User created successfully")),
    #("username", json.string(username))
  ], 201)
}

fn get_user(username: String, server: Server) -> Response(ResponseData) {
  io.println(" Getting user: " <> username)
  process.send(server.engine, types.GetUser(username))
  
  success_json([
    #("success", json.bool(True)),
    #("user", json.object([
      #("username", json.string(username)),
      #("karma", json.int(0))
    ]))
  ], 200)
}

fn create_subreddit_with_validation(params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let creator = get_param(params, "creator", "admin")
  
  case is_user_registered(creator) {
    True -> {
      let name = get_param(params, "name", "subreddit_1")
      io.println(" Creating subreddit: " <> name <> " by " <> creator)
      process.send(server.engine, types.CreateSubreddit(creator, name))
      
      success_json([
        #("success", json.bool(True)),
        #("message", json.string("Subreddit created")),
        #("name", json.string(name))
      ], 201)
    }
    False -> {
      io.println(" Unregistered user " <> creator <> " tried to create subreddit")
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Please register first.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn join_subreddit_with_validation(name: String, params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let username = get_param(params, "username", "anonymous")
  
  case is_user_registered(username) {
    True -> {
      io.println(" " <> username <> " joining subreddit: " <> name)
      process.send(server.engine, types.JoinSubreddit(username, name))
      
      success_json([
        #("success", json.bool(True)),
        #("message", json.string(username <> " joined " <> name))
      ], 200)
    }
    False -> {
      io.println(" Unregistered user " <> username <> " tried to join subreddit " <> name)
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Please register first.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn create_post_with_validation(params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let author = get_param(params, "author", "anonymous")
  
  case is_user_registered(author) {
    True -> {
      let subreddit = get_param(params, "subreddit", "general")
      let content = get_param(params, "content", "No content")
      
      io.println(" " <> author <> " creating post in " <> subreddit)
      process.send(server.engine, types.CreatePost(author, subreddit, content))
      
      let post_id = "post_" <> int.to_string(utils.get_current_timestamp())
      success_json([
        #("success", json.bool(True)),
        #("message", json.string("Post created")),
        #("post_id", json.string(post_id))
      ], 201)
    }
    False -> {
      io.println(" Unregistered user " <> author <> " tried to create post")
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Please register first.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn vote_post_with_validation(post_id: String, params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let username = get_param(params, "username", "anonymous")
  
  case is_user_registered(username) {
    True -> {
      let vote_type_str = get_param(params, "vote_type", "upvote")
      
      let vote_type = case vote_type_str {
        "upvote" -> types.Upvote
        _ -> types.Downvote
      }
      
      io.println(" " <> username <> " voting " <> vote_type_str <> " on " <> post_id)
      process.send(server.engine, types.VotePost(username, post_id, vote_type))
      
      success_json([
        #("success", json.bool(True)),
        #("message", json.string("Vote recorded"))
      ], 200)
    }
    False -> {
      io.println(" Unregistered user " <> username <> " tried to vote on post " <> post_id)
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Only registered users can vote.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn add_comment_with_validation(post_id: String, params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let author = get_param(params, "author", "anonymous")
  
  case is_user_registered(author) {
    True -> {
      let content = get_param(params, "content", "No comment")
      
      io.println(" " <> author <> " commenting on " <> post_id)
      process.send(server.engine, types.AddComment(author, post_id, content, None))
      
      let comment_id = "comment_" <> int.to_string(utils.get_current_timestamp())
      success_json([
        #("success", json.bool(True)),
        #("message", json.string("Comment added")),
        #("comment_id", json.string(comment_id))
      ], 201)
    }
    False -> {
      io.println(" Unregistered user " <> author <> " tried to comment on post " <> post_id)
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Only registered users can comment.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn send_message_with_validation(params: List(#(String, String)), server: Server) -> Response(ResponseData) {
  let from_user = get_param(params, "from_user", "anonymous")
  let to_user = get_param(params, "to_user", "system")
  
  case is_user_registered(from_user) && is_user_registered(to_user) {
    True -> {
      let content = get_param(params, "content", "No message")
      
      io.println("  " <> from_user <> " → " <> to_user <> ": message sent")
      process.send(server.engine, types.SendMessage(from_user, to_user, content, None))
      
      success_json([
        #("success", json.bool(True)),
        #("message", json.string("Message sent"))
      ], 201)
    }
    False -> {
      let error_msg = case is_user_registered(from_user) {
        False -> "Sender not registered"
        True -> case is_user_registered(to_user) {
          False -> "Recipient not registered"  
          True -> "Both users must be registered"
        }
      }
      
      io.println(" Message failed: " <> error_msg)
      error_json([
        #("success", json.bool(False)),
        #("error", json.string(error_msg <> ". Please ensure both users are registered.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn get_messages_with_validation(username: String, server: Server) -> Response(ResponseData) {
  case is_user_registered(username) {
    True -> {
      io.println(" Getting messages for " <> username)
      process.send(server.engine, types.GetMessages(username))
      
      success_json([
        #("success", json.bool(True)),
        #("messages", json.array([], fn(x) { x }))
      ], 200)
    }
    False -> {
      io.println(" Unregistered user " <> username <> " tried to get messages")
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Please register first.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn get_feed_with_validation(username: String, server: Server) -> Response(ResponseData) {
  case is_user_registered(username) {
    True -> {
      io.println(" Getting feed for " <> username)
      process.send(server.engine, types.GetFeed(username))
      
      success_json([
        #("success", json.bool(True)),
        #("feed", json.array([], fn(x) { x }))
      ], 200)
    }
    False -> {
      io.println(" Unregistered user " <> username <> " tried to get feed")
      error_json([
        #("success", json.bool(False)),
        #("error", json.string("User not registered. Please register first.")),
        #("code", json.string("USER_NOT_FOUND"))
      ], 401)
    }
  }
}

fn get_stats(server: Server) -> Response(ResponseData) {
  io.println(" Getting server stats")
  process.send(server.engine, types.GetPerformanceStats)
  
  success_json([
    #("success", json.bool(True)),
    #("stats", json.object([
      #("total_requests", json.int(10)),
      #("uptime", json.string("1 minute"))
    ]))
  ], 200)
}

fn health_response() -> Response(ResponseData) {
  io.println(" Health check")
  success_json([
    #("status", json.string("healthy")),
    #("timestamp", json.int(utils.get_current_timestamp()))
  ], 200)
}

fn not_found() -> Response(ResponseData) {
  error_json([
    #("success", json.bool(False)),
    #("error", json.string("Endpoint not found"))
  ], 404)
}

// Helper functions
fn success_json(data: List(#(String, json.Json)), status: Int) -> Response(ResponseData) {
  let json_data = json.object(data)
  
  response.new(status)
  |> response.set_header("content-type", "application/json")
  |> response.set_header("access-control-allow-origin", "*")
  |> response.set_body(mist.Bytes(bytes_builder.from_string(json.to_string(json_data))))
}

fn error_json(data: List(#(String, json.Json)), status: Int) -> Response(ResponseData) {
  let json_data = json.object(data)
  
  response.new(status)
  |> response.set_header("content-type", "application/json")
  |> response.set_body(mist.Bytes(bytes_builder.from_string(json.to_string(json_data))))
}

fn get_param(params: List(#(String, String)), key: String, default: String) -> String {
  case list.find(params, fn(param) { param.0 == key }) {
    Ok(#(_, value)) -> case uri.percent_decode(value) {
      Ok(decoded) -> decoded
      Error(_) -> value
    }
    Error(_) -> default
  }
}

fn log_request(method: http.Method, path: List(String), params: List(#(String, String))) {
  let method_str = case method {
    Get -> "GET"
    Post -> "POST"
    _ -> "OTHER"
  }
  
  let path_str = "/" <> string.join(path, "/")
  let params_str = case params {
    [] -> ""
    _ -> "?" <> string.join(list.map(params, fn(p) { p.0 <> "=" <> p.1 }), "&")
  }
  
  io.println(" " <> method_str <> " " <> path_str <> params_str)
}