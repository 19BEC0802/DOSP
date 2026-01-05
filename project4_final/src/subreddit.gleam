import gleam/dict
import gleam/list
import gleam/int
import types.{type Subreddit, Subreddit, type EngineState, EngineState}
import utils

pub fn create_subreddit(name: String, creator: String, state: EngineState) -> EngineState {
  let subreddit = Subreddit(
    name: name,
    members: [creator],
    member_count: 1,
    posts: [],
    created_at: utils.get_current_timestamp(),
  )
  
  let new_subreddits = dict.insert(state.subreddits, name, subreddit)
  EngineState(..state, subreddits: new_subreddits)
}

pub fn join_subreddit(username: String, subreddit_name: String, state: EngineState) -> EngineState {
  case dict.get(state.subreddits, subreddit_name) {
    Ok(subreddit) -> {
      case list.contains(subreddit.members, username) {
        True -> state
        False -> {
          let new_members = [username, ..subreddit.members]
          let updated_subreddit = Subreddit(
            ..subreddit,
            members: new_members,
            member_count: subreddit.member_count + 1,
          )
          let new_subreddits = dict.insert(state.subreddits, subreddit_name, updated_subreddit)
          EngineState(..state, subreddits: new_subreddits)
        }
      }
    }
    Error(_) -> state
  }
}

pub fn leave_subreddit(username: String, subreddit_name: String, state: EngineState) -> EngineState {
  case dict.get(state.subreddits, subreddit_name) {
    Ok(subreddit) -> {
      let new_members = list.filter(subreddit.members, fn(member) { member != username })
      let updated_subreddit = Subreddit(
        ..subreddit,
        members: new_members,
        member_count: subreddit.member_count - 1,
      )
      let new_subreddits = dict.insert(state.subreddits, subreddit_name, updated_subreddit)
      EngineState(..state, subreddits: new_subreddits)
    }
    Error(_) -> state
  }
}

pub fn add_post_to_subreddit(subreddit_name: String, post_id: String, state: EngineState) -> EngineState {
  case dict.get(state.subreddits, subreddit_name) {
    Ok(subreddit) -> {
      let new_posts = [post_id, ..subreddit.posts]
      let updated_subreddit = Subreddit(..subreddit, posts: new_posts)
      let new_subreddits = dict.insert(state.subreddits, subreddit_name, updated_subreddit)
      EngineState(..state, subreddits: new_subreddits)
    }
    Error(_) -> state
  }
}

pub fn get_subreddit_members(subreddit_name: String, state: EngineState) -> List(String) {
  case dict.get(state.subreddits, subreddit_name) {
    Ok(subreddit) -> subreddit.members
    Error(_) -> []
  }
}

pub fn get_popular_subreddits_zipf(state: EngineState) -> List(#(String, Int)) {
  dict.fold(state.subreddits, [], fn(acc, name, subreddit) {
    [#(name, subreddit.member_count), ..acc]
  })
  |> list.sort(fn(a: #(String, Int), b: #(String, Int)) { int.compare(b.1, a.1) }) // Sort by member count descending
}