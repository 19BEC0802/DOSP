import gleam/otp/actor
import gleam/erlang/process.{type Subject}
import gleam/list
import gleam/int
import gleam/option.{Some, None}
import types.{type EngineMessage, type ClientMessage, type ConnectionState}

pub type ClientBehavior {
  Poster
  Commenter
  Voter
  Lurker
}

pub type Client {
  Client(
    username: String,
    engine: Subject(EngineMessage),
    subreddits: List(String),
    is_active: Bool,
    connection_state: ConnectionState,
    behavior: ClientBehavior,
    activity_frequency: Int,
  )
}

// Helper function to generate correct subreddit names
fn get_available_subreddits(max_count: Int) -> List(String) {
  list.range(1, max_count)
  |> list.map(fn(i) { "subreddit_" <> int.to_string(i) })
}

pub fn start_client(username: String, behavior: ClientBehavior, engine: Subject(EngineMessage)) -> Result(Subject(ClientMessage), actor.StartError) {
  let client = Client(
    username: username,
    engine: engine,
    subreddits: [],
    is_active: True,
    connection_state: types.Online,
    behavior: behavior,
    activity_frequency: 1,
  )
  process.send(engine, types.RegisterUser(username))
  actor.start(client, handle_client_message)
}

fn handle_client_message(message: ClientMessage, client: Client) -> actor.Next(ClientMessage, Client) {
  case message {
    types.StartSimulation -> {
      perform_enhanced_user_activities(client)
      actor.continue(Client(..client, is_active: True))
    }

    types.StopSimulation -> {
      actor.continue(Client(..client, is_active: False))
    }

    types.GoOffline -> {
      process.send(client.engine, types.SetUserOnline(client.username, False))
      actor.continue(Client(..client, connection_state: types.Offline))
    }

    types.GoOnline -> {
      process.send(client.engine, types.SetUserOnline(client.username, True))
      actor.continue(Client(..client, connection_state: types.Online))
    }

    // Join specific subreddit (for Zipf distribution)
    types.JoinSpecificSubreddit(subreddit) -> {
      process.send(client.engine, types.JoinSubreddit(client.username, subreddit))
      let new_subreddits = case list.contains(client.subreddits, subreddit) {
        True -> client.subreddits
        False -> [subreddit, ..client.subreddits]
      }
      actor.continue(Client(..client, subreddits: new_subreddits))
    }

    types.JoinRandomSubreddit -> {
      //Use correct subreddit naming scheme
      let available_subreddits = get_available_subreddits(25)
      let subreddit = get_random_item(available_subreddits)
      process.send(client.engine, types.JoinSubreddit(client.username, subreddit))
      let new_subreddits = case list.contains(client.subreddits, subreddit) {
        True -> client.subreddits
        False -> [subreddit, ..client.subreddits]
      }
      actor.continue(Client(..client, subreddits: new_subreddits))
    }

    types.LeaveRandomSubreddit -> {
      case client.subreddits {
        [] -> actor.continue(client)
        [subreddit, ..rest] -> {
          process.send(client.engine, types.LeaveSubreddit(client.username, subreddit))
          actor.continue(Client(..client, subreddits: rest))
        }
      }
    }

    types.ClientCreatePost -> {
      case client.subreddits {
        [] -> {
          handle_client_message(types.JoinRandomSubreddit, client)
        }
        _ -> {
          let random_subreddit = get_random_subreddit(client.subreddits)
          let post_content = generate_enhanced_post_content(client.username, random_subreddit, client.behavior)
          process.send(client.engine, types.CreatePost(client.username, random_subreddit, post_content))
          actor.continue(client)
        }
      }
    }

    types.ClientCreateRepost -> {
      case client.subreddits {
        [] -> actor.continue(client)
        _ -> {
          let random_subreddit = get_random_subreddit(client.subreddits)
          let original_post_id = "post_" <> int.to_string(int.random(1000))
          process.send(client.engine, types.CreateRepost(client.username, original_post_id, random_subreddit))
          actor.continue(client)
        }
      }
    }

    types.ReplyToComment -> {
      let comment_id = "comment_" <> int.to_string(int.random(500))
      let reply_content = generate_comment_reply(client.username)
      let post_id = "post_" <> int.to_string(int.random(100))
      process.send(client.engine, types.AddComment(client.username, post_id, reply_content, Some(comment_id)))
      actor.continue(client)
    }

    types.CheckFeed -> {
      process.send(client.engine, types.GetFeed(client.username))
      actor.continue(client)
    }

    types.SendDirectMessage -> {
      let target_users = ["alice", "bob", "charlie", "diana", "eve"]
      let target_user = get_random_item(target_users)
      let message_content = generate_dm_content(client.username, target_user)
      process.send(client.engine, types.SendMessage(client.username, target_user, message_content, None))
      actor.continue(client)
    }

    types.VoteOnContent -> {
      let vote_type = case int.random(3) {
        0 -> types.Upvote
        1 -> types.Downvote
        _ -> types.Upvote
      }
      case int.random(2) {
        0 -> {
          let post_id = "post_" <> int.to_string(int.random(300))
          process.send(client.engine, types.VotePost(client.username, post_id, vote_type))
        }
        _ -> {
          let comment_id = "comment_" <> int.to_string(int.random(150))
          process.send(client.engine, types.VoteComment(client.username, comment_id, vote_type))
        }
      }
      actor.continue(client)
    }

    types.SetActivityFrequency(frequency) -> {
      actor.continue(Client(..client, activity_frequency: frequency))
    }

    _ -> actor.continue(client)
  }
}

// User activities with frequency-based behavior
fn perform_enhanced_user_activities(client: Client) {
  case client.connection_state {
    types.Offline -> Nil
    _ -> {
      let activities = generate_enhanced_activity_schedule(client.behavior)
      let frequency_multiplier = client.activity_frequency
      list.each(activities, fn(activity) {
        case int.random(10) < {2 + frequency_multiplier} {
          True -> {
            case activity {
              types.JoinRandomSubreddit -> {
                let available_subreddits = get_available_subreddits(25)
                let subreddit = get_random_item(available_subreddits)
                process.send(client.engine, types.JoinSubreddit(client.username, subreddit))
              }
              types.ClientCreatePost -> {
                case client.subreddits {
                  [] -> {
                    let fallback_subreddit = get_random_item(get_available_subreddits(25))
                    process.send(client.engine, types.JoinSubreddit(client.username, fallback_subreddit))
                    process.send(client.engine, types.CreatePost(client.username, fallback_subreddit, "Enhanced post by " <> client.username))
                  }
                  [subreddit, ..] -> {
                    let content = generate_enhanced_post_content(client.username, subreddit, client.behavior)
                    process.send(client.engine, types.CreatePost(client.username, subreddit, content))
                  }
                }
              }
              types.VoteOnContent -> {
                let vote_type = case int.random(4) { 0 -> types.Downvote _ -> types.Upvote }
                let post_id = "post_" <> int.to_string(int.random(300))
                process.send(client.engine, types.VotePost(client.username, post_id, vote_type))
              }
              types.CheckFeed -> {
                process.send(client.engine, types.GetFeed(client.username))
              }
              types.ClientCreateRepost -> {
                case client.subreddits {
                  [] -> Nil
                  [subreddit, ..] -> {
                    let original_post_id = "post_" <> int.to_string(int.random(200))
                    process.send(client.engine, types.CreateRepost(client.username, original_post_id, subreddit))
                  }
                }
              }
              types.ReplyToComment -> {
                let comment_id = "comment_" <> int.to_string(int.random(100))
                let reply_content = generate_comment_reply(client.username)
                let post_id = "post_" <> int.to_string(int.random(50))
                process.send(client.engine, types.AddComment(client.username, post_id, reply_content, Some(comment_id)))
              }
              _ -> Nil
            }
          }
          False -> Nil
        }
      })
      Nil
    }
  }
}

fn generate_enhanced_activity_schedule(behavior: ClientBehavior) -> List(ClientMessage) {
  case behavior {
    Poster -> [
      types.JoinRandomSubreddit,
      types.ClientCreatePost,
      types.ClientCreatePost,
      types.ClientCreatePost,
      types.VoteOnContent,
      types.CheckFeed,
      types.ClientCreateRepost,
    ]
    Commenter -> [
      types.JoinRandomSubreddit,
      types.ReplyToComment,
      types.ReplyToComment,
      types.ReplyToComment,
      types.VoteOnContent,
      types.ClientCreatePost,
      types.CheckFeed,
    ]
    Voter -> [
      types.CheckFeed,
      types.VoteOnContent,
      types.VoteOnContent,
      types.VoteOnContent,
      types.VoteOnContent,
      types.JoinRandomSubreddit,
      types.ReplyToComment,
    ]
    Lurker -> [
      types.CheckFeed,
      types.CheckFeed,
      types.JoinRandomSubreddit,
      types.VoteOnContent,
      types.LeaveRandomSubreddit,
    ]
  }
}

fn generate_enhanced_post_content(username: String, subreddit: String, behavior: ClientBehavior) -> String {
  let content_templates = case behavior {
    Poster -> [
      username <> " shares: Major breakthrough in " <> subreddit <> " community!",
      "Exclusive insights from " <> username <> " on " <> subreddit <> " developments",
      username <> " presents: Revolutionary ideas for " <> subreddit,
      "Deep analysis by " <> username <> ": The state of " <> subreddit <> " today",
      username <> " reveals: Hidden gems in " <> subreddit <> " space",
    ]
    Commenter -> [
      username <> " initiates thoughtful discussion in " <> subreddit,
      "Engaging question from " <> username <> " for " <> subreddit <> " experts",
      username <> " seeks community wisdom on " <> subreddit <> " challenges",
      "Collaborative post by " <> username <> " in " <> subreddit,
    ]
    Voter -> [
      username <> " shares quick thoughts on " <> subreddit,
      "Brief update from " <> username <> " about " <> subreddit,
      username <> " votes and contributes to " <> subreddit,
    ]
    Lurker -> [
      username <> " finally posts in " <> subreddit,
      "Rare contribution from " <> username <> " to " <> subreddit,
      username <> " breaks silence in " <> subreddit,
    ]
  }
  get_random_item(content_templates)
}

fn generate_comment_reply(username: String) -> String {
  let replies = [
    "Excellent analysis! - " <> username,
    "I respectfully disagree with this perspective - " <> username,
    "Thanks for this valuable insight! - " <> username,
    "Fascinating viewpoint from " <> username,
    username <> " adds: This perfectly captures my thoughts",
    "Building on this idea... - " <> username,
    username <> " clarifies: Here's another angle to consider",
  ]
  get_random_item(replies)
}

fn generate_dm_content(from_user: String, to_user: String) -> String {
  let messages = [
    "Hey " <> to_user <> "! " <> from_user <> " here. Your recent post was incredibly insightful!",
    from_user <> " to " <> to_user <> ": Would love to collaborate on a project together?",
    "Private message from " <> from_user <> ": " <> to_user <> ", check out this amazing discovery!",
    from_user <> " reaches out to " <> to_user <> ": How's your latest project going?",
    "Direct communication from " <> from_user <> ": " <> to_user <> ", need your expert opinion!",
  ]
  get_random_item(messages)
}

fn get_random_subreddit(subreddits: List(String)) -> String {
  get_random_item(subreddits)
}

fn get_random_item(items: List(String)) -> String {
  case list.drop(items, int.random(list.length(items))) {
    [item, ..] -> item
    [] -> "subreddit_1"  //Use correct fallback
  }
}

pub fn create_multiple_clients(count: Int, engine: Subject(EngineMessage)) -> List(Result(Subject(ClientMessage), actor.StartError)) {
  list.range(1, count)
  |> list.map(fn(i) {
    let username = "user_" <> int.to_string(i)
    let behavior = case int.random(4) {
      0 -> Poster
      1 -> Commenter
      2 -> Voter
      _ -> Lurker
    }
    start_client(username, behavior, engine)
  })
}